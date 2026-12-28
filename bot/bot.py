"""Windows VPS worker for the E.ROBOT MT5 terminal.

Run this process on the same Windows desktop session as MetaTrader 5. The bot
uses the Firebase Admin SDK, so its service-account key must never be shipped
inside the mobile application or committed to source control.
"""

from __future__ import annotations

import logging
import math
import os
import sys
import time
from datetime import datetime, timedelta
from typing import Any

if sys.platform != "win32":
    logging.basicConfig(level=logging.CRITICAL)
    logging.critical(
        "E.ROBOT MT5 bot requires Windows (Windows Server or Windows GUI VPS). "
        "MetaTrader 5 Python integration is not supported on this platform."
    )
    raise SystemExit(1)

import firebase_admin
import MetaTrader5 as mt5
import numpy as np
from firebase_admin import credentials, firestore, messaging

POLL_SECONDS = 2
MAGIC_NUMBER = 602712
SUPPORTED_SYMBOLS = {"XAUUSD", "EURUSD", "GBPUSD"}
logger = logging.getLogger("erobot")


def initialize_firestore() -> firestore.Client:
    key_path = os.environ.get("GOOGLE_APPLICATION_CREDENTIALS")
    if not key_path or not os.path.isfile(key_path):
        raise RuntimeError(
            "Set GOOGLE_APPLICATION_CREDENTIALS to the private Firebase "
            "service-account JSON file on this VPS."
        )
    if not firebase_admin._apps:
        firebase_admin.initialize_app(credentials.Certificate(key_path))
    return firestore.client()


def ema(values: np.ndarray, period: int) -> float:
    alpha = 2.0 / (period + 1)
    result = float(values[0])
    for value in values[1:]:
        result = alpha * float(value) + (1.0 - alpha) * result
    return result


def rsi(values: np.ndarray, period: int = 14) -> float:
    changes = np.diff(values[-(period + 1) :])
    gains = np.maximum(changes, 0)
    losses = np.maximum(-changes, 0)
    average_gain = float(np.mean(gains))
    average_loss = float(np.mean(losses))
    if average_loss == 0:
        return 100.0 if average_gain > 0 else 50.0
    relative_strength = average_gain / average_loss
    return 100.0 - 100.0 / (1.0 + relative_strength)


def market_snapshot(symbol: str) -> tuple[np.ndarray, float, float, float, float, float]:
    symbol_info = mt5.symbol_info(symbol)
    if symbol_info is None:
        raise RuntimeError(f"Symbol {symbol} is not available in MetaTrader 5.")
    if not symbol_info.visible and not mt5.symbol_select(symbol, True):
        raise RuntimeError(f"Could not enable symbol {symbol}: {mt5.last_error()}")
    rates = mt5.copy_rates_from_pos(symbol, mt5.TIMEFRAME_H1, 0, 300)
    if rates is None or len(rates) < 201:
        raise RuntimeError(f"Not enough H1 price history for {symbol}: {mt5.last_error()}")
    closes = np.asarray(rates["close"], dtype=float)
    fast = ema(closes[-240:], 60)
    slow = ema(closes[-300:], 200)
    current_rsi = rsi(closes)
    true_ranges = np.maximum(
        np.asarray(rates["high"][-15:], dtype=float) - np.asarray(rates["low"][-15:], dtype=float),
        np.abs(np.asarray(rates["high"][-15:], dtype=float) - closes[-15:]),
    )
    atr = max(float(np.mean(true_ranges)), float(symbol_info.point))
    return rates, fast, slow, current_rsi, atr, float(closes[-1])


def quality_score(fast: float, slow: float, atr: float, strength: float) -> int:
    spread_score = min(32.0, abs(fast - slow) / atr * 8.0)
    directional_rsi = min(8.0, abs(strength - 50.0) / 6.25)
    return int(max(0, min(100, round(60.0 + spread_score + directional_rsi))))


def write_chart_bars(rates: np.ndarray) -> list[dict[str, float | int]]:
    bars: list[dict[str, float | int]] = []
    for row in rates[-200:]:
        bars.append(
            {
                "time": int(row["time"]),
                "open": float(row["open"]),
                "high": float(row["high"]),
                "low": float(row["low"]),
                "close": float(row["close"]),
            }
        )
    return bars


def send_signal_notification(user: dict[str, Any], signal: str, symbol: str) -> None:
    token = user.get("fcm_token")
    if not token:
        return
    try:
        messaging.send(
            messaging.Message(
                notification=messaging.Notification(
                    title="E.ROBOT AI market signal",
                    body=f"E.ROBOT: {symbol} {signal} detected",
                ),
                data={"symbol": symbol, "signal": signal},
                token=token,
            )
        )
    except Exception:
        logger.exception("Could not send FCM notification")


def update_metrics(user_ref: Any, account: Any, rates: np.ndarray | None = None) -> None:
    positions = mt5.positions_get()
    floating_profit = sum(float(position.profit) for position in positions or [])
    history = mt5.history_deals_get(datetime.now() - timedelta(days=3650), datetime.now())
    closing_deals = [
        deal
        for deal in (history or [])
        if deal.entry in (mt5.DEAL_ENTRY_OUT, mt5.DEAL_ENTRY_OUT_BY)
    ]
    net_profit = sum(float(d.profit + d.commission + d.swap) for d in closing_deals)
    wins = sum(1 for deal in closing_deals if deal.profit + deal.commission + deal.swap > 0)
    total = len(closing_deals)
    update: dict[str, Any] = {
        "balance": float(account.balance),
        "profit": floating_profit,
        "net_profit": net_profit,
        "win_rate": (wins / total * 100.0) if total else 0.0,
        "total_trades": total,
        "updated_at": firestore.SERVER_TIMESTAMP,
    }
    if rates is not None:
        update["chart_bars"] = write_chart_bars(rates)
    user_ref.update(update)


def _rounded_volume(symbol_info: Any, requested: float) -> float:
    step = float(symbol_info.volume_step or 0.01)
    volume = math.floor(requested / step) * step
    return round(min(volume, float(symbol_info.volume_max)), 8)


def _risk_limited_volume(user: dict[str, Any], account: Any, symbol_info: Any) -> float:
    requested = float(user.get("lot", 0.05))
    stop_pips = max(1.0, float(user.get("stop_loss", 25)))
    risk_percent = max(0.0, min(100.0, float(user.get("risk_per_trade", 1.5))))
    pip_size = float(symbol_info.point) * (10.0 if symbol_info.digits in (3, 5) else 1.0)
    stop_distance = stop_pips * pip_size
    tick_size = float(symbol_info.trade_tick_size or symbol_info.point)
    tick_value = float(symbol_info.trade_tick_value or 0.0)
    if tick_size <= 0 or tick_value <= 0:
        raise RuntimeError(f"{symbol_info.name} does not expose a usable tick value for risk sizing.")
    loss_per_lot = stop_distance / tick_size * tick_value
    risk_budget = float(account.balance) * risk_percent / 100.0
    risk_volume = risk_budget / loss_per_lot
    return _rounded_volume(symbol_info, min(requested, risk_volume))


def _order_fill_mode(symbol_info: Any) -> int:
    supported = int(symbol_info.filling_mode)
    for mode in (mt5.ORDER_FILLING_IOC, mt5.ORDER_FILLING_FOK, mt5.ORDER_FILLING_RETURN):
        if supported & (1 << mode):
            return mode
    return mt5.ORDER_FILLING_RETURN


def open_market_order(
    user: dict[str, Any], symbol: str, side: str, quality: int, account: Any
) -> None:
    stop_pips = float(user.get("stop_loss", 25))
    target_pips = float(user.get("take_profit", 75))
    if not math.isfinite(stop_pips) or not math.isfinite(target_pips) or stop_pips <= 0 or target_pips <= 0:
        raise ValueError("Stop loss and take profit must be positive finite pip values.")
    symbol_info = mt5.symbol_info(symbol)
    if symbol_info is None:
        raise RuntimeError(f"Symbol {symbol} is not available in MetaTrader 5.")
    if not symbol_info.visible and not mt5.symbol_select(symbol, True):
        raise RuntimeError(f"Could not enable symbol {symbol}: {mt5.last_error()}")
    tick = mt5.symbol_info_tick(symbol)
    if tick is None:
        raise RuntimeError(f"No live quote for {symbol}: {mt5.last_error()}")

    volume = _risk_limited_volume(user, account, symbol_info)
    if volume < float(symbol_info.volume_min):
        raise RuntimeError("Risk-sized volume is below the broker's minimum lot size.")
    pip_size = float(symbol_info.point) * (10.0 if symbol_info.digits in (3, 5) else 1.0)
    is_buy = side == "BUY"
    price = float(tick.ask if is_buy else tick.bid)
    stop = stop_pips * pip_size
    target = target_pips * pip_size
    digits = int(symbol_info.digits)
    request = {
        "action": mt5.TRADE_ACTION_DEAL,
        "symbol": symbol,
        "volume": volume,
        "type": mt5.ORDER_TYPE_BUY if is_buy else mt5.ORDER_TYPE_SELL,
        "price": price,
        "sl": round(price - stop if is_buy else price + stop, digits),
        "tp": round(price + target if is_buy else price - target, digits),
        "deviation": 20,
        "magic": MAGIC_NUMBER,
        "comment": f"E.ROBOT AI q{quality}",
        "type_time": mt5.ORDER_TIME_GTC,
        "type_filling": _order_fill_mode(symbol_info),
    }
    result = mt5.order_send(request)
    if result is None or result.retcode not in (
        mt5.TRADE_RETCODE_DONE,
        mt5.TRADE_RETCODE_DONE_PARTIAL,
    ):
        raise RuntimeError(f"Order rejected: {result}; MT5 error: {mt5.last_error()}")
    logger.info("Opened %s %s %.2f lots (ticket %s)", side, symbol, volume, result.order)


def close_all_positions() -> None:
    for position in mt5.positions_get() or []:
        tick = mt5.symbol_info_tick(position.symbol)
        if tick is None:
            logger.error("No quote available to close position %s", position.ticket)
            continue
        is_buy_position = position.type == mt5.POSITION_TYPE_BUY
        request = {
            "action": mt5.TRADE_ACTION_DEAL,
            "symbol": position.symbol,
            "position": position.ticket,
            "volume": position.volume,
            "type": mt5.ORDER_TYPE_SELL if is_buy_position else mt5.ORDER_TYPE_BUY,
            "price": float(tick.bid if is_buy_position else tick.ask),
            "deviation": 30,
            "magic": MAGIC_NUMBER,
            "comment": "E.ROBOT close all",
            "type_time": mt5.ORDER_TIME_GTC,
            "type_filling": _order_fill_mode(mt5.symbol_info(position.symbol)),
        }
        result = mt5.order_send(request)
        if result is None or result.retcode not in (
            mt5.TRADE_RETCODE_DONE,
            mt5.TRADE_RETCODE_DONE_PARTIAL,
        ):
            logger.error("Could not close position %s: %s", position.ticket, result)


def record_closed_trades(db: firestore.Client, user_ref: Any, quality: int) -> None:
    history = mt5.history_deals_get(datetime.now() - timedelta(days=30), datetime.now())
    grouped: dict[int, list[Any]] = {}
    for deal in history or []:
        position_id = int(getattr(deal, "position_id", 0))
        if position_id and deal.entry in (mt5.DEAL_ENTRY_OUT, mt5.DEAL_ENTRY_OUT_BY):
            grouped.setdefault(position_id, []).append(deal)

    trades_ref = user_ref.collection("trades")
    for position_id, closing_deals in grouped.items():
        trade_ref = trades_ref.document(str(position_id))
        if trade_ref.get().exists:
            continue
        total_profit = sum(
            float(deal.profit + deal.commission + deal.swap) for deal in closing_deals
        )
        final_deal = max(closing_deals, key=lambda deal: deal.time)
        entry_deals = mt5.history_deals_get(
            datetime.fromtimestamp(min(deal.time for deal in closing_deals) - 30),
            datetime.fromtimestamp(final_deal.time),
            group=f"*{final_deal.symbol}*",
        )
        entry = next(
            (
                deal
                for deal in (entry_deals or [])
                if int(getattr(deal, "position_id", 0)) == position_id
                and deal.entry == mt5.DEAL_ENTRY_IN
            ),
            None,
        )
        trade_ref.set(
            {
                "symbol": final_deal.symbol,
                "type": "BUY" if entry and entry.type == mt5.DEAL_TYPE_BUY else "SELL",
                "lot": float(final_deal.volume),
                "quality": int(quality),
                "profit": total_profit,
                "time": datetime.fromtimestamp(final_deal.time),
                "ticket": position_id,
            }
        )


def process_chat(db: firestore.Client, user_ref: Any, user: dict[str, Any]) -> None:
    messages = db.collection("chat").order_by("time", direction=firestore.Query.DESCENDING).limit(30).get()
    for message in reversed(messages):
        data = message.to_dict() or {}
        text = str(data.get("text", ""))
        normalized = text.lower()
        if (
            data.get("uid") == "AI_ASSISTANT"
            or data.get("ai_replied")
            or not any(word in normalized for word in ("gold", "xauusd"))
        ):
            continue
        try:
            rates, fast, slow, strength, _atr, last_price = market_snapshot("XAUUSD")
            trend = "bullish" if fast > slow else "bearish"
            response = (
                f"XAUUSD H1 is {trend}: EMA 60 is {fast:.3f} and EMA 200 is {slow:.3f}; "
                f"RSI(14) is {strength:.1f}, last close {last_price:.3f}. "
                "These indicators are historical signals, not a prediction or a guarantee. "
                "Use a demo account and apply independent risk controls."
            )
            db.collection("chat").add(
                {
                    "uid": "AI_ASSISTANT",
                    "email": "E.ROBOT AI ASSISTANT",
                    "text": response,
                    "time": firestore.SERVER_TIMESTAMP,
                    "reply_to": message.id,
                }
            )
            message.reference.update({"ai_replied": True})
        except Exception:
            logger.exception("Failed to prepare AI chat response for message %s", message.id)


def clear_command_if_unchanged(user_ref: Any, command: str) -> None:
    transaction = user_ref._client.transaction()
    snapshot = user_ref.get(transaction=transaction)
    current = snapshot.to_dict() or {}
    if current.get("command") == command:
        transaction.update(user_ref, {"command": "", "updated_at": firestore.SERVER_TIMESTAMP})
    transaction.commit()


def connect_terminal(user_ref: Any, user: dict[str, Any]) -> bool:
    login = int(str(user.get("mt5_login", "")).strip())
    password = str(user.get("mt5_password", ""))
    server = str(user.get("mt5_server", "Deriv-Server")).strip()
    if not login or not password or not server:
        raise ValueError("MT5 login, trading password, and broker server are required.")

    mt5.shutdown()
    if not mt5.initialize(login=login, password=password, server=server):
        logger.error("MT5 initialize failed: %s", mt5.last_error())
        user_ref.update({"status": "DISCONNECTED"})
        return False
    account = mt5.account_info()
    if account is None:
        logger.error("MT5 account info unavailable: %s", mt5.last_error())
        mt5.shutdown()
        user_ref.update({"status": "DISCONNECTED"})
        return False
    user_ref.update(
        {
            "status": "ARMED",
            "balance": float(account.balance),
            "profit": 0.0,
            "updated_at": firestore.SERVER_TIMESTAMP,
        }
    )
    return True


def handle_command(user_ref: Any, user: dict[str, Any], command: str) -> None:
    if command == "/connect":
        connect_terminal(user_ref, user)
    elif command == "/start":
        account = mt5.account_info()
        if account is None:
            user_ref.update({"status": "DISCONNECTED"})
            logger.error("Cannot start the bot: connect a valid MT5 account first.")
        elif (
            (str(user.get("account_type", "DEMO")).upper() == "REAL")
            != (account.trade_mode == mt5.ACCOUNT_TRADE_MODE_REAL)
        ):
            user_ref.update({"status": "ARMED"})
            logger.error("Selected account type does not match the connected MT5 account.")
        else:
            user_ref.update({"status": "ACTIVE"})
    elif command == "/stop":
        user_ref.update({"status": "ARMED"})
    elif command == "/close_all":
        if mt5.terminal_info() is not None:
            close_all_positions()
        user_ref.update({"status": "ARMED"})
    clear_command_if_unchanged(user_ref, command)


def run_worker() -> None:
    uid = os.environ.get("EROBOT_UID", "").strip()
    if not uid:
        raise RuntimeError("Set EROBOT_UID to the target Firebase users/{uid} document.")
    db = initialize_firestore()
    user_ref = db.collection("users").document(uid)
    if not user_ref.get().exists:
        raise RuntimeError(f"Firestore document users/{uid} does not exist.")

    last_signal: str | None = None
    logger.info("E.ROBOT worker started for uid %s; polling every %s seconds.", uid, POLL_SECONDS)
    while True:
        try:
            snapshot = user_ref.get()
            user = snapshot.to_dict() or {}
            command = str(user.get("command", "")).strip()
            if command in {"/connect", "/start", "/stop", "/close_all"}:
                try:
                    handle_command(user_ref, user, command)
                except (ValueError, RuntimeError, TypeError):
                    logger.exception("Could not execute command %s", command)
                    if command == "/connect":
                        user_ref.update({"status": "DISCONNECTED"})
                    clear_command_if_unchanged(user_ref, command)
                user = user_ref.get().to_dict() or {}
            elif command:
                logger.warning("Ignoring unsupported command %r", command)
                clear_command_if_unchanged(user_ref, command)

            if mt5.terminal_info() is not None:
                account = mt5.account_info()
                if account is None:
                    user_ref.update({"status": "DISCONNECTED"})
                else:
                    rates: np.ndarray | None = None
                    quality = int(user.get("ai_quality", 0))
                    if user.get("status") == "ACTIVE":
                        symbol = str(user.get("symbol", "XAUUSD")).upper()
                        if symbol not in SUPPORTED_SYMBOLS:
                            raise ValueError(f"Unsupported symbol {symbol}.")
                        rates, fast, slow, current_rsi, atr, _close = market_snapshot(symbol)
                        quality = quality_score(fast, slow, atr, current_rsi)
                        side = "BUY" if fast > slow else "SELL"
                        signal = f"STRONG {side}" if quality > 80 else side
                        user_ref.update({"ai_quality": quality, "ai_signal": signal})
                        if signal != last_signal and signal.startswith("STRONG"):
                            send_signal_notification(user, signal, symbol)
                        last_signal = signal

                        daily_start = datetime.now().replace(hour=0, minute=0, second=0, microsecond=0)
                        today_deals = mt5.history_deals_get(daily_start, datetime.now()) or []
                        realized_today = sum(
                            float(deal.profit + deal.commission + deal.swap)
                            for deal in today_deals
                            if deal.entry in (mt5.DEAL_ENTRY_OUT, mt5.DEAL_ENTRY_OUT_BY)
                        )
                        floating_today = sum(
                            float(position.profit) for position in (mt5.positions_get() or [])
                        )
                        daily_limit = abs(float(user.get("max_daily_loss", 100.0)))
                        if realized_today + floating_today <= -daily_limit:
                            close_all_positions()
                            user_ref.update({"status": "ARMED"})
                            logger.warning("Daily loss limit reached; positions closed and bot armed.")
                        elif not (mt5.positions_get(symbol=symbol) or []):
                            record_closed_trades(db, user_ref, quality)
                            minimum_quality = int(user.get("min_quality", 85))
                            if quality >= max(0, min(100, minimum_quality)):
                                open_market_order(user, symbol, side, quality, account)
                            else:
                                logger.info(
                                    "Signal quality %s%% is below the configured %s%% entry threshold.",
                                    quality,
                                    minimum_quality,
                                )
                    else:
                        rates = mt5.copy_rates_from_pos(
                            str(user.get("symbol", "XAUUSD")), mt5.TIMEFRAME_H1, 0, 300
                        )

                    record_closed_trades(db, user_ref, quality)
                    update_metrics(user_ref, account, rates)
                    process_chat(db, user_ref, user)
            elif user.get("status") in {"ARMED", "ACTIVE"}:
                user_ref.update({"status": "DISCONNECTED"})
            time.sleep(POLL_SECONDS)
        except KeyboardInterrupt:
            logger.info("Shutdown requested.")
            mt5.shutdown()
            break
        except Exception:
            logger.exception("Worker iteration failed; will retry after polling delay.")
            time.sleep(POLL_SECONDS)


if __name__ == "__main__":
    logging.basicConfig(
        level=os.environ.get("LOG_LEVEL", "INFO").upper(),
        format="%(asctime)s %(levelname)s %(name)s: %(message)s",
    )
    try:
        run_worker()
    except Exception:
        logger.exception("E.ROBOT could not start.")
        raise SystemExit(1)
