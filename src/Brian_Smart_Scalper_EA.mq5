//+------------------------------------------------------------------+
//|                                       Brian_Smart_Scalper_EA.mq5  |
//|                         Brian Smart Scalper EA                    |
//|                         Copyright (c) 2026                       |
//+------------------------------------------------------------------+
#property copyright "Copyright (c) 2026 Brian Smart Scalper EA"
#property version   "1.00"
#property strict
#property description "Rule-based, risk-first forex scalping Expert Advisor for MetaTrader 5."
#property description "No martingale, grid trading, averaging, or loss-recovery multiplication."

#include <Trade/Trade.mqh>

//--- General
input group "General"
input string          InpEAName                 = "Brian Smart Scalper EA";
input ulong           InpMagicNumber            = 26012026;
input ENUM_TIMEFRAMES InpTimeframe              = PERIOD_M5;
input bool            InpAllowBuy               = true;
input bool            InpAllowSell              = true;
input bool            InpAutoTrading             = true;
input bool            InpOnePositionPerSymbol   = true;
input int             InpMaxTradesPerDay        = 10;

//--- Trend and entry model
input group "Trend and Entry Model"
input int             InpFastEMAPeriod          = 9;
input int             InpSlowEMAPeriod          = 21;
input int             InpRSIPeriod               = 14;
input double          InpRSIBuyLevel            = 55.0;
input double          InpRSISellLevel           = 45.0;
input int             InpATRPeriod              = 14;
input double          InpMinBodyATRRatio        = 0.20;
input double          InpMinATRPoints            = 20.0;

//--- Stops and position sizing
input group "Stops and Position Sizing"
input bool            InpUseATRStops            = true;
input double          InpStopLossPoints         = 150.0;
input double          InpTakeProfitPoints       = 250.0;
input double          InpATRStopMultiplier       = 1.50;
input double          InpATRTargetMultiplier     = 2.00;
input bool            InpUseRiskBasedLots        = true;
input double          InpRiskPercent             = 0.50;
input double          InpFixedLot                = 0.01;
input double          InpMaxLot                 = 2.00;

//--- Account protections
input group "Account Protections"
input double          InpDailyProfitLimit        = 100.0;
input double          InpDailyLossLimit          = 100.0;
input double          InpMaxDrawdownPercent      = 10.0;
input bool            InpCloseOnDailyLimit       = false;

//--- Trade management
input group "Trade Management"
input bool            InpUseBreakEven            = true;
input double          InpBreakEvenTriggerPoints  = 120.0;
input double          InpBreakEvenPlusPoints     = 10.0;
input bool            InpUseTrailingStop         = true;
input double          InpTrailingStartPoints     = 180.0;
input double          InpTrailingDistancePoints  = 100.0;
input double          InpTrailingStepPoints      = 20.0;

//--- Filters
input group "Filters"
input double          InpMaxSpreadPoints        = 35.0;
input bool            InpUseSessionFilter        = true;
input int             InpSessionStartHour       = 7;
input int             InpSessionEndHour         = 20;
input bool            InpAvoidFridayLate        = true;
input int             InpFridayCutoffHour       = 17;

//--- Visuals and diagnostics
input group "Dashboard"
input bool            InpShowDashboard           = true;
input bool            InpPrintDiagnostics        = true;

CTrade   g_trade;
int      g_fast_ema_handle = INVALID_HANDLE;
int      g_slow_ema_handle = INVALID_HANDLE;
int      g_rsi_handle      = INVALID_HANDLE;
int      g_atr_handle      = INVALID_HANDLE;
datetime g_last_bar_time   = 0;
string   g_last_action      = "Initialising";

//+------------------------------------------------------------------+
//| Utility helpers                                                  |
//+------------------------------------------------------------------+
int VolumeDigits()
{
   double step = SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_STEP);
   int digits = 0;
   while(step < 1.0 && digits < 8) { step *= 10.0; digits++; }
   return digits;
}

double NormalizeVolume(const double requested)
{
   double min_lot = SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_MIN);
   double max_lot = SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_MAX);
   double step    = SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_STEP);
   double cap     = MathMin(max_lot, InpMaxLot);
   if(step <= 0.0) return 0.0;
   double volume = MathMax(min_lot, MathMin(cap, requested));
   volume = MathFloor(volume / step) * step;
   if(volume < min_lot) volume = min_lot;
   return NormalizeDouble(volume, VolumeDigits());
}

double CurrentSpreadPoints()
{
   MqlTick tick;
   if(!SymbolInfoTick(_Symbol, tick)) return 999999.0;
   return (tick.ask - tick.bid) / _Point;
}

bool IsNewBar()
{
   datetime current = iTime(_Symbol, InpTimeframe, 0);
   if(current <= 0 || current == g_last_bar_time) return false;
   g_last_bar_time = current;
   return true;
}

bool CopyIndicatorValue(const int handle, const int shift, double &value)
{
   double buffer[1];
   ArraySetAsSeries(buffer, true);
   if(CopyBuffer(handle, 0, shift, 1, buffer) != 1) return false;
   value = buffer[0];
   return true;
}

bool IsWithinSession()
{
   if(!InpUseSessionFilter) return true;
   MqlDateTime now;
   TimeToStruct(TimeCurrent(), now);
   if(now.day_of_week == 0 || now.day_of_week == 6) return false;
   if(InpAvoidFridayLate && now.day_of_week == 5 && now.hour >= InpFridayCutoffHour) return false;
   if(InpSessionStartHour == InpSessionEndHour) return true;
   if(InpSessionStartHour < InpSessionEndHour)
      return (now.hour >= InpSessionStartHour && now.hour < InpSessionEndHour);
   return (now.hour >= InpSessionStartHour || now.hour < InpSessionEndHour);
}

datetime StartOfDay()
{
   MqlDateTime now;
   TimeToStruct(TimeCurrent(), now);
   now.hour = 0; now.min = 0; now.sec = 0;
   return StructToTime(now);
}

double DailyClosedProfit()
{
   if(!HistorySelect(StartOfDay(), TimeCurrent())) return 0.0;
   double total = 0.0;
   int deals = HistoryDealsTotal();
   for(int i = 0; i < deals; i++)
   {
      ulong ticket = HistoryDealGetTicket(i);
      if(ticket == 0) continue;
      if(HistoryDealGetString(ticket, DEAL_SYMBOL) != _Symbol) continue;
      if((ulong)HistoryDealGetInteger(ticket, DEAL_MAGIC) != InpMagicNumber) continue;
      long type = HistoryDealGetInteger(ticket, DEAL_ENTRY);
      if(type == DEAL_ENTRY_OUT || type == DEAL_ENTRY_OUT_BY)
      {
         total += HistoryDealGetDouble(ticket, DEAL_PROFIT);
         total += HistoryDealGetDouble(ticket, DEAL_SWAP);
         total += HistoryDealGetDouble(ticket, DEAL_COMMISSION);
      }
   }
   return total;
}

double FloatingProfit()
{
   double total = 0.0;
   for(int i = PositionsTotal() - 1; i >= 0; i--)
   {
      ulong ticket = PositionGetTicket(i);
      if(ticket == 0) continue;
      if(PositionGetString(POSITION_SYMBOL) != _Symbol) continue;
      if((ulong)PositionGetInteger(POSITION_MAGIC) != InpMagicNumber) continue;
      total += PositionGetDouble(POSITION_PROFIT) + PositionGetDouble(POSITION_SWAP);
   }
   return total;
}

int PositionsForSymbol()
{
   int count = 0;
   for(int i = PositionsTotal() - 1; i >= 0; i--)
   {
      ulong ticket = PositionGetTicket(i);
      if(ticket == 0) continue;
      if(PositionGetString(POSITION_SYMBOL) == _Symbol &&
         (ulong)PositionGetInteger(POSITION_MAGIC) == InpMagicNumber) count++;
   }
   return count;
}

int TradesToday()
{
   if(!HistorySelect(StartOfDay(), TimeCurrent())) return 0;
   int count = 0;
   for(int i = 0; i < HistoryDealsTotal(); i++)
   {
      ulong ticket = HistoryDealGetTicket(i);
      if(ticket == 0) continue;
      if(HistoryDealGetString(ticket, DEAL_SYMBOL) != _Symbol) continue;
      if((ulong)HistoryDealGetInteger(ticket, DEAL_MAGIC) != InpMagicNumber) continue;
      if(HistoryDealGetInteger(ticket, DEAL_ENTRY) == DEAL_ENTRY_IN)
         count++;
   }
   return count;
}

bool DailyLimitsAllowTrading()
{
   double pnl = DailyClosedProfit() + FloatingProfit();
   if(InpDailyProfitLimit > 0.0 && pnl >= InpDailyProfitLimit) return false;
   if(InpDailyLossLimit > 0.0 && pnl <= -InpDailyLossLimit) return false;
   double balance = AccountInfoDouble(ACCOUNT_BALANCE);
   double equity  = AccountInfoDouble(ACCOUNT_EQUITY);
   if(InpMaxDrawdownPercent > 0.0 && balance > 0.0)
   {
      double drawdown = (balance - equity) / balance * 100.0;
      if(drawdown >= InpMaxDrawdownPercent) return false;
   }
   if(InpMaxTradesPerDay > 0 && TradesToday() >= InpMaxTradesPerDay) return false;
   return true;
}

void CloseManagedPositions(const string reason)
{
   if(!InpCloseOnDailyLimit) return;
   for(int i = PositionsTotal() - 1; i >= 0; i--)
   {
      ulong ticket = PositionGetTicket(i);
      if(ticket == 0) continue;
      if(PositionGetString(POSITION_SYMBOL) != _Symbol) continue;
      if((ulong)PositionGetInteger(POSITION_MAGIC) != InpMagicNumber) continue;
      if(g_trade.PositionClose(ticket)) g_last_action = "Closed: " + reason;
   }
}

//+------------------------------------------------------------------+
//| Signal and sizing                                                |
//+------------------------------------------------------------------+
int TrendDirection()
{
   double fast1, slow1;
   if(!CopyIndicatorValue(g_fast_ema_handle, 1, fast1) ||
      !CopyIndicatorValue(g_slow_ema_handle, 1, slow1)) return 0;
   if(fast1 > slow1) return 1;
   if(fast1 < slow1) return -1;
   return 0;
}

bool EntrySignal(const int direction, double &atr_value)
{
   double fast1, fast2, slow1, slow2, rsi1;
   if(!CopyIndicatorValue(g_fast_ema_handle, 1, fast1) ||
      !CopyIndicatorValue(g_fast_ema_handle, 2, fast2) ||
      !CopyIndicatorValue(g_slow_ema_handle, 1, slow1) ||
      !CopyIndicatorValue(g_slow_ema_handle, 2, slow2) ||
      !CopyIndicatorValue(g_rsi_handle, 1, rsi1) ||
      !CopyIndicatorValue(g_atr_handle, 1, atr_value)) return false;

   MqlRates candles[3];
   ArraySetAsSeries(candles, true);
   if(CopyRates(_Symbol, InpTimeframe, 1, 3, candles) < 3) return false;
   double body = MathAbs(candles[0].close - candles[0].open);
   bool bullish_candle = candles[0].close > candles[0].open && candles[0].close > candles[1].close;
   bool bearish_candle = candles[0].close < candles[0].open && candles[0].close < candles[1].close;
   bool momentum_ok = body >= atr_value * InpMinBodyATRRatio;
   if(atr_value / _Point < InpMinATRPoints || !momentum_ok) return false;

   if(direction > 0)
      return fast1 > slow1 && fast1 >= fast2 && rsi1 >= InpRSIBuyLevel && bullish_candle;
   if(direction < 0)
      return fast1 < slow1 && fast1 <= fast2 && rsi1 <= InpRSISellLevel && bearish_candle;
   return false;
}

double CalculateLotSize(const double stop_points)
{
   if(!InpUseRiskBasedLots) return NormalizeVolume(InpFixedLot);
   double balance   = AccountInfoDouble(ACCOUNT_BALANCE);
   double risk_cash = balance * InpRiskPercent / 100.0;
   double tick_size = SymbolInfoDouble(_Symbol, SYMBOL_TRADE_TICK_SIZE);
   double tick_value= SymbolInfoDouble(_Symbol, SYMBOL_TRADE_TICK_VALUE);
   if(risk_cash <= 0.0 || stop_points <= 0.0 || tick_size <= 0.0 || tick_value <= 0.0)
      return NormalizeVolume(InpFixedLot);
   double price_distance = stop_points * _Point;
   double loss_per_lot = price_distance / tick_size * tick_value;
   if(loss_per_lot <= 0.0) return NormalizeVolume(InpFixedLot);
   return NormalizeVolume(risk_cash / loss_per_lot);
}

bool BuildStops(const int direction, const double atr, double &sl, double &tp)
{
   MqlTick tick;
   if(!SymbolInfoTick(_Symbol, tick)) return false;
   double sl_points = InpStopLossPoints;
   double tp_points = InpTakeProfitPoints;
   if(InpUseATRStops)
   {
      sl_points = atr / _Point * InpATRStopMultiplier;
      tp_points = atr / _Point * InpATRTargetMultiplier;
   }
   int stops_level = (int)SymbolInfoInteger(_Symbol, SYMBOL_TRADE_STOPS_LEVEL);
   double minimum = MathMax((double)stops_level + 2.0, 1.0);
   sl_points = MathMax(sl_points, minimum);
   tp_points = MathMax(tp_points, minimum);
   if(direction > 0)
   {
      sl = NormalizeDouble(tick.ask - sl_points * _Point, _Digits);
      tp = NormalizeDouble(tick.ask + tp_points * _Point, _Digits);
   }
   else
   {
      sl = NormalizeDouble(tick.bid + sl_points * _Point, _Digits);
      tp = NormalizeDouble(tick.bid - tp_points * _Point, _Digits);
   }
   return true;
}

//+------------------------------------------------------------------+
//| Position management                                               |
//+------------------------------------------------------------------+
void ManagePositions()
{
   MqlTick tick;
   if(!SymbolInfoTick(_Symbol, tick)) return;
   for(int i = PositionsTotal() - 1; i >= 0; i--)
   {
      ulong ticket = PositionGetTicket(i);
      if(ticket == 0 || PositionGetString(POSITION_SYMBOL) != _Symbol ||
         (ulong)PositionGetInteger(POSITION_MAGIC) != InpMagicNumber) continue;
      long type = PositionGetInteger(POSITION_TYPE);
      double open = PositionGetDouble(POSITION_PRICE_OPEN);
      double current_sl = PositionGetDouble(POSITION_SL);
      double current_tp = PositionGetDouble(POSITION_TP);
      double profit_points = (type == POSITION_TYPE_BUY) ? (tick.bid - open) / _Point : (open - tick.ask) / _Point;
      double new_sl = current_sl;
      bool modify = false;
      if(InpUseBreakEven && profit_points >= InpBreakEvenTriggerPoints)
      {
         double be = (type == POSITION_TYPE_BUY) ? open + InpBreakEvenPlusPoints * _Point : open - InpBreakEvenPlusPoints * _Point;
         if((type == POSITION_TYPE_BUY && (current_sl == 0.0 || be > current_sl)) ||
            (type == POSITION_TYPE_SELL && (current_sl == 0.0 || be < current_sl))) { new_sl = be; modify = true; }
      }
      if(InpUseTrailingStop && profit_points >= InpTrailingStartPoints)
      {
         double trail = (type == POSITION_TYPE_BUY) ? tick.bid - InpTrailingDistancePoints * _Point : tick.ask + InpTrailingDistancePoints * _Point;
         if((type == POSITION_TYPE_BUY && (new_sl == 0.0 || trail > new_sl + InpTrailingStepPoints * _Point)) ||
            (type == POSITION_TYPE_SELL && (new_sl == 0.0 || trail < new_sl - InpTrailingStepPoints * _Point))) { new_sl = trail; modify = true; }
      }
      if(modify)
      {
         new_sl = NormalizeDouble(new_sl, _Digits);
         if(!g_trade.PositionModify(ticket, new_sl, current_tp) && InpPrintDiagnostics)
            Print("PositionModify failed for ", ticket, ": ", g_trade.ResultRetcodeDescription());
      }
   }
}

void TryOpenTrade()
{
   if(!InpAutoTrading || !DailyLimitsAllowTrading()) { CloseManagedPositions("risk limit"); return; }
   if(!IsWithinSession() || CurrentSpreadPoints() > InpMaxSpreadPoints) return;
   if(InpOnePositionPerSymbol && PositionsForSymbol() > 0) return;
   int direction = TrendDirection();
   if(direction > 0 && !InpAllowBuy) return;
   if(direction < 0 && !InpAllowSell) return;
   if(direction == 0) return;
   double atr = 0.0;
   if(!EntrySignal(direction, atr)) return;
   double sl, tp;
   if(!BuildStops(direction, atr, sl, tp)) return;
   double tick_size  = SymbolInfoDouble(_Symbol, SYMBOL_TRADE_TICK_SIZE);
   double stop_points = (tick_size > 0.0) ? MathAbs((direction > 0 ? SymbolInfoDouble(_Symbol, SYMBOL_ASK) - sl : sl - SymbolInfoDouble(_Symbol, SYMBOL_BID)) / _Point) : InpStopLossPoints;
   double lots = CalculateLotSize(stop_points);
   if(lots <= 0.0) return;
   g_trade.SetExpertMagicNumber(InpMagicNumber);
   g_trade.SetDeviationInPoints(10);
   bool sent = (direction > 0) ? g_trade.Buy(lots, _Symbol, 0.0, sl, tp, InpEAName) : g_trade.Sell(lots, _Symbol, 0.0, sl, tp, InpEAName);
   if(sent) g_last_action = (direction > 0 ? "Buy opened" : "Sell opened");
   else if(InpPrintDiagnostics) Print("Order failed: ", g_trade.ResultRetcodeDescription(), " / retcode=", g_trade.ResultRetcode());
}

//+------------------------------------------------------------------+
//| Dashboard                                                        |
//+------------------------------------------------------------------+
string TrendText()
{
   int trend = TrendDirection();
   if(trend > 0) return "Bullish";
   if(trend < 0) return "Bearish";
   return "Neutral";
}

void UpdateDashboard()
{
   if(!InpShowDashboard) { Comment(""); return; }
   double daily = DailyClosedProfit();
   double floating = FloatingProfit();
   double balance = AccountInfoDouble(ACCOUNT_BALANCE);
   double equity = AccountInfoDouble(ACCOUNT_EQUITY);
   string status = InpAutoTrading ? "ENABLED" : "DISABLED";
   if(!DailyLimitsAllowTrading()) status = "BLOCKED BY RISK LIMIT";
   string text = StringFormat(
      "%s\nSymbol: %s | Timeframe: %s\nTrading: %s | Last action: %s\nBalance: %.2f | Equity: %.2f\nDaily P/L: %.2f | Floating P/L: %.2f\nSpread: %.1f points | Trend: %s\nTrades today: %d / %d | Positions: %d\nRisk: %s %.2f%% | Buy: %s | Sell: %s\nSession: %s | BE: %s | Trail: %s",
      InpEAName, _Symbol, EnumToString(InpTimeframe), status, g_last_action, balance, equity, daily, floating,
      CurrentSpreadPoints(), TrendText(), TradesToday(), InpMaxTradesPerDay, PositionsForSymbol(),
      InpUseRiskBasedLots ? "Risk" : "Fixed lot", InpUseRiskBasedLots ? InpRiskPercent : InpFixedLot,
      InpAllowBuy ? "ON" : "OFF", InpAllowSell ? "ON" : "OFF", IsWithinSession() ? "OPEN" : "CLOSED",
      InpUseBreakEven ? "ON" : "OFF", InpUseTrailingStop ? "ON" : "OFF");
   Comment(text);
}

//+------------------------------------------------------------------+
//| Expert lifecycle                                                  |
//+------------------------------------------------------------------+
int OnInit()
{
   if(InpFastEMAPeriod <= 0 || InpSlowEMAPeriod <= InpFastEMAPeriod || InpRSIPeriod <= 0 || InpATRPeriod <= 0)
      return INIT_PARAMETERS_INCORRECT;
   if(InpRiskPercent < 0.0 || InpFixedLot <= 0.0 || InpMaxLot <= 0.0) return INIT_PARAMETERS_INCORRECT;
   g_fast_ema_handle = iMA(_Symbol, InpTimeframe, InpFastEMAPeriod, 0, MODE_EMA, PRICE_CLOSE);
   g_slow_ema_handle = iMA(_Symbol, InpTimeframe, InpSlowEMAPeriod, 0, MODE_EMA, PRICE_CLOSE);
   g_rsi_handle = iRSI(_Symbol, InpTimeframe, InpRSIPeriod, PRICE_CLOSE);
   g_atr_handle = iATR(_Symbol, InpTimeframe, InpATRPeriod);
   if(g_fast_ema_handle == INVALID_HANDLE || g_slow_ema_handle == INVALID_HANDLE || g_rsi_handle == INVALID_HANDLE || g_atr_handle == INVALID_HANDLE)
      return INIT_FAILED;
   g_trade.SetExpertMagicNumber(InpMagicNumber);
   g_last_action = "Ready";
   UpdateDashboard();
   return INIT_SUCCEEDED;
}

void OnDeinit(const int reason)
{
   if(g_fast_ema_handle != INVALID_HANDLE) IndicatorRelease(g_fast_ema_handle);
   if(g_slow_ema_handle != INVALID_HANDLE) IndicatorRelease(g_slow_ema_handle);
   if(g_rsi_handle != INVALID_HANDLE) IndicatorRelease(g_rsi_handle);
   if(g_atr_handle != INVALID_HANDLE) IndicatorRelease(g_atr_handle);
   Comment("");
}

void OnTick()
{
   ManagePositions();
   UpdateDashboard();
   if(IsNewBar()) TryOpenTrade();
}
//+------------------------------------------------------------------+
