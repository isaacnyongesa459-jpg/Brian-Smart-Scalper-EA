//+------------------------------------------------------------------+
//|                                      Brian_Smart_Scalper_EA.mq5   |
//|                    Rule-based MetaTrader 5 Expert Advisor        |
//|                                                                  |
//| This implementation follows the written strategy specification   |
//| in this repository. No separately verifiable original EA source  |
//| was supplied with that specification.                            |
//+------------------------------------------------------------------+
#property copyright "Brian Smart Scalper EA"
#property version   "2.00"
#property strict
#property description "EMA/RSI entries with ATR risk controls for MetaTrader 5."
#property description "Educational software; test on demo. No profitability is guaranteed."

#include <Trade/Trade.mqh>

//--- Required defaults
input group "General"
input string          InpSymbol                    = "EURUSDc";
input ENUM_TIMEFRAMES InpTimeframe                 = PERIOD_M5;
input ulong           InpMagicNumber               = 23112026;
input int             InpMaxPositions              = 4;
input bool            InpAllowBuy                  = true;
input bool            InpAllowSell                 = true;

input group "Signal indicators"
input int             InpFastEMAPeriod             = 20;
input int             InpSlowEMAPeriod             = 50;
input int             InpRSIPeriod                 = 14;
input double          InpBuyRSIMin                 = 52.0;
input double          InpBuyRSIMax                 = 68.0;
input double          InpSellRSIMin                = 32.0;
input double          InpSellRSIMax                = 48.0;
input int             InpATRPeriod                 = 14;

input group "Risk and exits"
input double          InpRiskPercent               = 0.50;
input double          InpDailyLossLimitPercent      = 3.0;
input double          InpStopLossATRMultiplier      = 1.5;
input double          InpTakeProfitRiskReward       = 2.0;
input double          InpBreakEvenAtR               = 1.0;
input double          InpBreakEvenOffsetPoints      = 2.0;
input double          InpTrailingStartAtR           = 1.5;
input double          InpTrailingATRMultiplier      = 1.0;

input group "Execution filters"
input double          InpMaxSpreadPoints            = 25.0;
input int             InpSlippagePoints             = 15;
input double          InpFreeMarginReservePercent   = 30.0;

input group "Dashboard"
input bool            InpShowDashboard              = true;
input bool            InpPrintDiagnostics           = true;

CTrade   g_trade;
int      g_fastEmaHandle = INVALID_HANDLE;
int      g_slowEmaHandle = INVALID_HANDLE;
int      g_rsiHandle     = INVALID_HANDLE;
int      g_atrHandle     = INVALID_HANDLE;
datetime g_lastBarTime  = 0;
string   g_lastAction   = "Initializing";

void CloseMyPositions();
string RiskGlobalVariableName(const long positionIdentifier);

//+------------------------------------------------------------------+
//| General utilities                                                |
//+------------------------------------------------------------------+
void LogMessage(const string message)
{
   if(InpPrintDiagnostics)
      Print("Brian Smart Scalper EA: ", message);
}

bool ReadBufferValue(const int handle, const int shift, double &value)
{
   if(handle == INVALID_HANDLE || BarsCalculated(handle) <= shift)
      return false;
   double values[1];
   if(CopyBuffer(handle, 0, shift, 1, values) != 1)
      return false;
   value = values[0];
   return (value != EMPTY_VALUE);
}

int VolumeDigits()
{
   double step = SymbolInfoDouble(InpSymbol, SYMBOL_VOLUME_STEP);
   int digits = 0;
   while(step > 0.0 && step < 1.0 && digits < 8)
   {
      step *= 10.0;
      digits++;
   }
   return digits;
}

double NormalizePriceToTick(const double price, const bool roundUp)
{
   double tickSize = SymbolInfoDouble(InpSymbol, SYMBOL_TRADE_TICK_SIZE);
   int digits = (int)SymbolInfoInteger(InpSymbol, SYMBOL_DIGITS);
   if(tickSize <= 0.0)
      return NormalizeDouble(price, digits);
   double units = price / tickSize;
   double rounded = roundUp ? MathCeil(units - 1.0e-10) : MathFloor(units + 1.0e-10);
   return NormalizeDouble(rounded * tickSize, digits);
}

double CurrentSpreadPoints()
{
   MqlTick tick;
   double point = SymbolInfoDouble(InpSymbol, SYMBOL_POINT);
   if(point <= 0.0 || !SymbolInfoTick(InpSymbol, tick))
      return 1.0e9;
   return (tick.ask - tick.bid) / point;
}

bool IsNewBar()
{
   datetime barTime = iTime(InpSymbol, InpTimeframe, 0);
   if(barTime <= 0 || barTime == g_lastBarTime)
      return false;
   g_lastBarTime = barTime;
   return true;
}

//+------------------------------------------------------------------+
//| History and daily-loss accounting                                |
//+------------------------------------------------------------------+
datetime StartOfServerDay()
{
   MqlDateTime now;
   TimeToStruct(TimeCurrent(), now);
   now.hour = 0;
   now.min = 0;
   now.sec = 0;
   return StructToTime(now);
}

double DealNetValue(const ulong dealTicket)
{
   return HistoryDealGetDouble(dealTicket, DEAL_PROFIT)
        + HistoryDealGetDouble(dealTicket, DEAL_SWAP)
        + HistoryDealGetDouble(dealTicket, DEAL_COMMISSION)
        + HistoryDealGetDouble(dealTicket, DEAL_FEE);
}

double TodayAccountRealizedPnl()
{
   datetime from = StartOfServerDay();
   datetime to = TimeCurrent();
   if(!HistorySelect(from, to))
      return 0.0;
   double total = 0.0;
   for(int i = 0; i < HistoryDealsTotal(); i++)
   {
      ulong ticket = HistoryDealGetTicket(i);
      if(ticket != 0)
         total += DealNetValue(ticket);
   }
   return total;
}

double TodayMyRealizedPnl()
{
   datetime from = StartOfServerDay();
   datetime to = TimeCurrent();
   if(!HistorySelect(from, to))
      return 0.0;
   double total = 0.0;
   for(int i = 0; i < HistoryDealsTotal(); i++)
   {
      ulong ticket = HistoryDealGetTicket(i);
      if(ticket == 0)
         continue;
      if(HistoryDealGetString(ticket, DEAL_SYMBOL) != InpSymbol)
         continue;
      if((ulong)HistoryDealGetInteger(ticket, DEAL_MAGIC) != InpMagicNumber)
         continue;
      // Sum all deals so entry commissions/fees are not omitted.
      total += DealNetValue(ticket);
   }
   return total;
}

double MyFloatingPnl()
{
   double total = 0.0;
   for(int i = PositionsTotal() - 1; i >= 0; i--)
   {
      ulong ticket = PositionGetTicket(i);
      if(ticket == 0)
         continue;
      if(PositionGetString(POSITION_SYMBOL) != InpSymbol ||
         (ulong)PositionGetInteger(POSITION_MAGIC) != InpMagicNumber)
         continue;
      total += PositionGetDouble(POSITION_PROFIT) + PositionGetDouble(POSITION_SWAP);
   }
   return total;
}

int CountMyPositions()
{
   int count = 0;
   for(int i = PositionsTotal() - 1; i >= 0; i--)
   {
      ulong ticket = PositionGetTicket(i);
      if(ticket == 0)
         continue;
      if(PositionGetString(POSITION_SYMBOL) == InpSymbol &&
         (ulong)PositionGetInteger(POSITION_MAGIC) == InpMagicNumber)
         count++;
   }
   return count;
}

bool DailyLossLimitReached()
{
   if(InpDailyLossLimitPercent <= 0.0)
      return false;

   double balance = AccountInfoDouble(ACCOUNT_BALANCE);
   double dayStartBalance = balance - TodayAccountRealizedPnl();
   if(dayStartBalance <= 0.0)
      dayStartBalance = balance;
   if(dayStartBalance <= 0.0)
      return false;

   double myTodayPnl = TodayMyRealizedPnl() + MyFloatingPnl();
   double lossLimitCash = dayStartBalance * InpDailyLossLimitPercent / 100.0;
   if(myTodayPnl > -lossLimitCash)
      return false;

   g_lastAction = "Daily loss limit reached";
   CloseMyPositions();
   return true;
}

void CloseMyPositions()
{
   for(int i = PositionsTotal() - 1; i >= 0; i--)
   {
      ulong ticket = PositionGetTicket(i);
      if(ticket == 0)
         continue;
      if(PositionGetString(POSITION_SYMBOL) != InpSymbol ||
         (ulong)PositionGetInteger(POSITION_MAGIC) != InpMagicNumber)
         continue;

      bool requestSent = g_trade.PositionClose(ticket);
      uint retcode = g_trade.ResultRetcode();
      if(!requestSent || (retcode != TRADE_RETCODE_DONE &&
                          retcode != TRADE_RETCODE_DONE_PARTIAL &&
                          retcode != TRADE_RETCODE_PLACED))
      {
         LogMessage(StringFormat("Could not close EA position %I64u: %s (retcode %u)",
                                  ticket, g_trade.ResultRetcodeDescription(), retcode));
      }
      else
      {
         LogMessage(StringFormat("Close request accepted for EA position %I64u (retcode %u)",
                                  ticket, retcode));
      }
   }
}

//+------------------------------------------------------------------+
//| Entry signals                                                    |
//+------------------------------------------------------------------+
int GetEntrySignal(double &atrValue)
{
   double fastEma, slowEma, rsi;
   if(!ReadBufferValue(g_fastEmaHandle, 1, fastEma) ||
      !ReadBufferValue(g_slowEmaHandle, 1, slowEma) ||
      !ReadBufferValue(g_rsiHandle, 1, rsi) ||
      !ReadBufferValue(g_atrHandle, 1, atrValue))
      return 0;

   double closedPrice = iClose(InpSymbol, InpTimeframe, 1);
   if(closedPrice <= 0.0 || atrValue <= 0.0)
      return 0;

   if(fastEma > slowEma && closedPrice > fastEma &&
      rsi >= InpBuyRSIMin && rsi <= InpBuyRSIMax)
      return 1;

   if(fastEma < slowEma && closedPrice < fastEma &&
      rsi >= InpSellRSIMin && rsi <= InpSellRSIMax)
      return -1;

   return 0;
}

//+------------------------------------------------------------------+
//| Risk, stop, and margin calculations                              |
//+------------------------------------------------------------------+
bool BuildInitialStops(const int direction, const double atrValue,
                       const MqlTick &tick, double &stopLoss,
                       double &takeProfit, double &entryPrice)
{
   double point = SymbolInfoDouble(InpSymbol, SYMBOL_POINT);
   if(point <= 0.0 || atrValue <= 0.0)
      return false;

   int stopsLevel = (int)SymbolInfoInteger(InpSymbol, SYMBOL_TRADE_STOPS_LEVEL);
   double minimumDistance = (MathMax(stopsLevel, 0) + 2.0) * point;
   double stopDistance = MathMax(atrValue * InpStopLossATRMultiplier, minimumDistance);
   entryPrice = (direction > 0) ? tick.ask : tick.bid;

   if(direction > 0)
   {
      stopLoss = NormalizePriceToTick(MathMin(entryPrice - stopDistance,
                                               tick.bid - minimumDistance), false);
      double actualRisk = entryPrice - stopLoss;
      double target = entryPrice + actualRisk * InpTakeProfitRiskReward;
      double tickSize = SymbolInfoDouble(InpSymbol, SYMBOL_TRADE_TICK_SIZE);
      target = MathMax(target, MathMax(tick.bid + minimumDistance, tick.ask + tickSize));
      takeProfit = NormalizePriceToTick(target, true);
      return (stopLoss < tick.bid && takeProfit > tick.ask);
   }

   stopLoss = NormalizePriceToTick(MathMax(entryPrice + stopDistance,
                                           tick.ask + minimumDistance), true);
   double actualRisk = stopLoss - entryPrice;
   double target = entryPrice - actualRisk * InpTakeProfitRiskReward;
   double tickSize = SymbolInfoDouble(InpSymbol, SYMBOL_TRADE_TICK_SIZE);
   target = MathMin(target, MathMin(tick.ask - minimumDistance, tick.bid - tickSize));
   takeProfit = NormalizePriceToTick(target, false);
   return (stopLoss > tick.ask && takeProfit < tick.bid);
}

double CalculateRiskVolume(const ENUM_ORDER_TYPE orderType,
                           const double entryPrice, const double stopLoss)
{
   double equity = AccountInfoDouble(ACCOUNT_EQUITY);
   double riskBudget = equity * InpRiskPercent / 100.0;
   if(equity <= 0.0 || riskBudget <= 0.0)
      return 0.0;

   double oneLotPnl = 0.0;
   if(!OrderCalcProfit(orderType, InpSymbol, 1.0, entryPrice, stopLoss, oneLotPnl))
   {
      LogMessage(StringFormat("OrderCalcProfit failed for risk sizing (error %d)", GetLastError()));
      return 0.0;
   }
   double lossPerLot = MathAbs(oneLotPnl);
   if(lossPerLot <= 0.0 || oneLotPnl >= 0.0)
      return 0.0;

   double minVolume = SymbolInfoDouble(InpSymbol, SYMBOL_VOLUME_MIN);
   double maxVolume = SymbolInfoDouble(InpSymbol, SYMBOL_VOLUME_MAX);
   double step = SymbolInfoDouble(InpSymbol, SYMBOL_VOLUME_STEP);
   if(minVolume <= 0.0 || maxVolume < minVolume || step <= 0.0)
      return 0.0;

   double rawVolume = MathMin(riskBudget / lossPerLot, maxVolume);
   // Floor to a broker-valid step. Never force minimum volume if it exceeds risk.
   double volume = MathFloor((rawVolume + 1.0e-12) / step) * step;
   volume = NormalizeDouble(volume, VolumeDigits());
   if(volume < minVolume || volume > maxVolume)
      return 0.0;

   double finalPnl = 0.0;
   if(!OrderCalcProfit(orderType, InpSymbol, volume, entryPrice, stopLoss, finalPnl))
      return 0.0;
   if(MathAbs(finalPnl) > riskBudget + MathMax(0.01, riskBudget * 1.0e-8))
      return 0.0;

   return volume;
}

bool HasSufficientMargin(const ENUM_ORDER_TYPE orderType, const double volume,
                         const double entryPrice)
{
   double requiredMargin = 0.0;
   if(!OrderCalcMargin(orderType, InpSymbol, volume, entryPrice, requiredMargin) ||
      requiredMargin <= 0.0)
   {
      LogMessage(StringFormat("OrderCalcMargin failed (error %d)", GetLastError()));
      return false;
   }
   double freeMarginAfter = AccountInfoDouble(ACCOUNT_MARGIN_FREE) - requiredMargin;
   double reserve = AccountInfoDouble(ACCOUNT_EQUITY) * InpFreeMarginReservePercent / 100.0;
   return (freeMarginAfter >= reserve);
}

bool TradingPermissionsAllow(const int direction)
{
   if(!TerminalInfoInteger(TERMINAL_TRADE_ALLOWED) ||
      !MQLInfoInteger(MQL_TRADE_ALLOWED) ||
      !AccountInfoInteger(ACCOUNT_TRADE_ALLOWED) ||
      !AccountInfoInteger(ACCOUNT_TRADE_EXPERT))
      return false;

   long mode = SymbolInfoInteger(InpSymbol, SYMBOL_TRADE_MODE);
   if(mode == SYMBOL_TRADE_MODE_DISABLED || mode == SYMBOL_TRADE_MODE_CLOSEONLY)
      return false;
   if(direction > 0 && mode == SYMBOL_TRADE_MODE_SHORTONLY)
      return false;
   if(direction < 0 && mode == SYMBOL_TRADE_MODE_LONGONLY)
      return false;
   return true;
}

bool HasAnyPositionOnSymbol()
{
   for(int i = PositionsTotal() - 1; i >= 0; i--)
   {
      ulong ticket = PositionGetTicket(i);
      if(ticket != 0 && PositionGetString(POSITION_SYMBOL) == InpSymbol)
         return true;
   }
   return false;
}

//+------------------------------------------------------------------+
//| Order execution                                                  |
//+------------------------------------------------------------------+
void OpenTrade()
{
   if(DailyLossLimitReached())
      return;

   if(CurrentSpreadPoints() > InpMaxSpreadPoints)
      return;

   double atrValue = 0.0;
   int direction = GetEntrySignal(atrValue);
   if(direction == 0 || (direction > 0 && !InpAllowBuy) ||
      (direction < 0 && !InpAllowSell))
      return;

   if(!TradingPermissionsAllow(direction))
      return;

   long marginMode = AccountInfoInteger(ACCOUNT_MARGIN_MODE);
   bool isHedging = (marginMode == ACCOUNT_MARGIN_MODE_RETAIL_HEDGING);
   if(CountMyPositions() >= InpMaxPositions)
      return;

   // Netting accounts merge same-symbol orders into one position and cannot
   // safely isolate another owner's exposure. Only trade a flat symbol there.
   if(!isHedging && HasAnyPositionOnSymbol())
      return;

   MqlTick tick;
   if(!SymbolInfoTick(InpSymbol, tick))
      return;

   double stopLoss, takeProfit, entryPrice;
   if(!BuildInitialStops(direction, atrValue, tick, stopLoss, takeProfit, entryPrice))
      return;

   ENUM_ORDER_TYPE orderType = (direction > 0) ? ORDER_TYPE_BUY : ORDER_TYPE_SELL;
   double volume = CalculateRiskVolume(orderType, entryPrice, stopLoss);
   if(volume <= 0.0)
   {
      LogMessage("Trade skipped: safe risk-based volume is below broker minimum or unavailable.");
      return;
   }
   if(!HasSufficientMargin(orderType, volume, entryPrice))
   {
      LogMessage("Trade skipped: free-margin reserve would be breached.");
      return;
   }

   g_trade.SetExpertMagicNumber(InpMagicNumber);
   g_trade.SetDeviationInPoints((ulong)InpSlippagePoints);
   if(!g_trade.SetTypeFillingBySymbol(InpSymbol))
   {
      LogMessage("Trade skipped: could not set broker-supported filling mode.");
      return;
   }

   bool sent = false;
   if(direction > 0)
      sent = g_trade.Buy(volume, InpSymbol, 0.0, stopLoss, takeProfit, "Brian Smart Scalper EA");
   else
      sent = g_trade.Sell(volume, InpSymbol, 0.0, stopLoss, takeProfit, "Brian Smart Scalper EA");

   uint retcode = g_trade.ResultRetcode();
   if(!sent || (retcode != TRADE_RETCODE_DONE && retcode != TRADE_RETCODE_DONE_PARTIAL &&
                retcode != TRADE_RETCODE_PLACED))
   {
      LogMessage(StringFormat("Order failed: %s (retcode %u)",
                              g_trade.ResultRetcodeDescription(), retcode));
      return;
   }

   g_lastAction = (direction > 0) ? "Buy opened" : "Sell opened";
   LogMessage(StringFormat("%s request accepted: %.2f lots, SL %.*f, TP %.*f",
                           direction > 0 ? "Buy" : "Sell", volume,
                           (int)SymbolInfoInteger(InpSymbol, SYMBOL_DIGITS), stopLoss,
                           (int)SymbolInfoInteger(InpSymbol, SYMBOL_DIGITS), takeProfit));

   // Save the actual filled entry-to-stop distance for the newly opened position only.
   long newPositionIdentifier = -1;
   ulong resultDeal = g_trade.ResultDeal();
   if(resultDeal > 0 && HistoryDealSelect(resultDeal))
      newPositionIdentifier = (long)HistoryDealGetInteger(resultDeal, DEAL_POSITION_ID);
   for(int i = PositionsTotal() - 1; i >= 0; i--)
   {
      ulong ticket = PositionGetTicket(i);
      if(ticket == 0 || PositionGetString(POSITION_SYMBOL) != InpSymbol ||
         (ulong)PositionGetInteger(POSITION_MAGIC) != InpMagicNumber)
         continue;
      long identifier = PositionGetInteger(POSITION_IDENTIFIER);
      if(newPositionIdentifier > 0 && identifier != newPositionIdentifier)
         continue;
      if(newPositionIdentifier <= 0)
         continue;
      double open = PositionGetDouble(POSITION_PRICE_OPEN);
      double actualSL = PositionGetDouble(POSITION_SL);
      if(identifier > 0 && actualSL > 0.0)
      {
         GlobalVariableSet(RiskGlobalVariableName(identifier), MathAbs(open - actualSL));
      }
   }
}

//+------------------------------------------------------------------+
//| R-based break-even and ATR trailing management                   |
//+------------------------------------------------------------------+
string RiskGlobalVariableName(const long positionIdentifier)
{
   return StringFormat("BSS_R_%I64u_%I64d", InpMagicNumber, positionIdentifier);
}

double InitialRiskForPosition(const long positionIdentifier,
                              const double openPrice, const double currentSL,
                              const datetime openTime)
{
   string key = RiskGlobalVariableName(positionIdentifier);
   if(GlobalVariableCheck(key))
   {
      double stored = GlobalVariableGet(key);
      if(stored > 0.0)
         return stored;
   }

   // Recover the original stop from the entry order after a terminal restart.
   datetime from = (openTime > 60) ? openTime - 60 : 0;
   if(HistorySelect(from, TimeCurrent()))
   {
      for(int i = 0; i < HistoryDealsTotal(); i++)
      {
         ulong deal = HistoryDealGetTicket(i);
         if(deal == 0 || HistoryDealGetString(deal, DEAL_SYMBOL) != InpSymbol ||
            (long)HistoryDealGetInteger(deal, DEAL_POSITION_ID) != positionIdentifier)
            continue;
         long entry = HistoryDealGetInteger(deal, DEAL_ENTRY);
         if(entry != DEAL_ENTRY_IN && entry != DEAL_ENTRY_INOUT)
            continue;
         ulong order = (ulong)HistoryDealGetInteger(deal, DEAL_ORDER);
         double originalSL = HistoryOrderGetDouble(order, ORDER_SL);
         if(originalSL > 0.0)
         {
            double risk = MathAbs(openPrice - originalSL);
            if(risk > 0.0)
            {
               GlobalVariableSet(key, risk);
               return risk;
            }
         }
      }
   }

   // Conservative fallback if historical order data is unavailable.
   if(currentSL > 0.0 && MathAbs(openPrice - currentSL) > 0.0)
   {
      double risk = MathAbs(openPrice - currentSL);
      GlobalVariableSet(key, risk);
      return risk;
   }
   return 0.0;
}

void ManageOpenPositions()
{
   MqlTick tick;
   if(!SymbolInfoTick(InpSymbol, tick))
      return;

   double point = SymbolInfoDouble(InpSymbol, SYMBOL_POINT);
   double atr = 0.0;
   bool hasAtr = ReadBufferValue(g_atrHandle, 1, atr);
   int stopsLevel = (int)SymbolInfoInteger(InpSymbol, SYMBOL_TRADE_STOPS_LEVEL);
   int freezeLevel = (int)SymbolInfoInteger(InpSymbol, SYMBOL_TRADE_FREEZE_LEVEL);
   double minimumDistance = (MathMax(MathMax(stopsLevel, freezeLevel), 0) + 1.0) * point;

   for(int i = PositionsTotal() - 1; i >= 0; i--)
   {
      ulong ticket = PositionGetTicket(i);
      if(ticket == 0 || PositionGetString(POSITION_SYMBOL) != InpSymbol ||
         (ulong)PositionGetInteger(POSITION_MAGIC) != InpMagicNumber)
         continue;

      long type = PositionGetInteger(POSITION_TYPE);
      double openPrice = PositionGetDouble(POSITION_PRICE_OPEN);
      double currentSL = PositionGetDouble(POSITION_SL);
      double currentTP = PositionGetDouble(POSITION_TP);
      long identifier = PositionGetInteger(POSITION_IDENTIFIER);
      datetime openTime = (datetime)PositionGetInteger(POSITION_TIME);
      double risk = InitialRiskForPosition(identifier, openPrice, currentSL, openTime);
      if(risk <= 0.0 || point <= 0.0)
         continue;

      double profitDistance = (type == POSITION_TYPE_BUY)
                            ? tick.bid - openPrice
                            : openPrice - tick.ask;
      double candidateSL = currentSL;
      bool shouldModify = false;

      if(profitDistance >= risk * InpBreakEvenAtR)
      {
         double breakEven = (type == POSITION_TYPE_BUY)
                          ? openPrice + InpBreakEvenOffsetPoints * point
                          : openPrice - InpBreakEvenOffsetPoints * point;
         if((type == POSITION_TYPE_BUY && (candidateSL == 0.0 || breakEven > candidateSL)) ||
            (type == POSITION_TYPE_SELL && (candidateSL == 0.0 || breakEven < candidateSL)))
         {
            candidateSL = breakEven;
            shouldModify = true;
         }
      }

      if(profitDistance >= risk * InpTrailingStartAtR && hasAtr && atr > 0.0)
      {
         double trailingDistance = MathMax(atr * InpTrailingATRMultiplier, minimumDistance);
         double trailing = (type == POSITION_TYPE_BUY)
                         ? tick.bid - trailingDistance
                         : tick.ask + trailingDistance;
         if((type == POSITION_TYPE_BUY && (candidateSL == 0.0 || trailing > candidateSL)) ||
            (type == POSITION_TYPE_SELL && (candidateSL == 0.0 || trailing < candidateSL)))
         {
            candidateSL = trailing;
            shouldModify = true;
         }
      }

      if(!shouldModify)
         continue;

      candidateSL = (type == POSITION_TYPE_BUY)
                  ? NormalizePriceToTick(candidateSL, false)
                  : NormalizePriceToTick(candidateSL, true);
      bool distanceOkay = (type == POSITION_TYPE_BUY)
                        ? (candidateSL < tick.bid - minimumDistance)
                        : (candidateSL > tick.ask + minimumDistance);
      bool tightensStop = (type == POSITION_TYPE_BUY)
                        ? (currentSL == 0.0 || candidateSL > currentSL)
                        : (currentSL == 0.0 || candidateSL < currentSL);
      if(!distanceOkay || !tightensStop)
         continue;

      bool modifySent = g_trade.PositionModify(ticket, candidateSL, currentTP);
      uint modifyRetcode = g_trade.ResultRetcode();
      if(!modifySent || (modifyRetcode != TRADE_RETCODE_DONE &&
                         modifyRetcode != TRADE_RETCODE_NO_CHANGES &&
                         modifyRetcode != TRADE_RETCODE_PLACED))
      {
         LogMessage(StringFormat("PositionModify failed for %I64u: %s (retcode %u)",
                                  ticket, g_trade.ResultRetcodeDescription(),
                                  modifyRetcode));
      }
   }
}

//+------------------------------------------------------------------+
//| On-chart status                                                  |
//+------------------------------------------------------------------+
void UpdateDashboard()
{
   if(!InpShowDashboard)
   {
      Comment("");
      return;
   }
   double todayPnl = TodayMyRealizedPnl() + MyFloatingPnl();
   string status = DailyLossLimitReached() ? "LOSS LIMIT — entries blocked" : "Ready / waiting";
   string text = StringFormat(
      "Brian Smart Scalper EA\nSymbol: %s | Timeframe: %s\nStatus: %s\n"
      "Daily EA P/L: %.2f | Daily loss cap: %.2f%%\nSpread: %.1f / %.1f points\n"
      "EA positions: %d / %d | Risk per trade: %.2f%%\nLast action: %s",
      InpSymbol, EnumToString(InpTimeframe), status, todayPnl,
      InpDailyLossLimitPercent, CurrentSpreadPoints(), InpMaxSpreadPoints,
      CountMyPositions(), InpMaxPositions, InpRiskPercent, g_lastAction);
   Comment(text);
}

//+------------------------------------------------------------------+
//| Expert lifecycle                                                 |
//+------------------------------------------------------------------+
int OnInit()
{
   if(StringLen(InpSymbol) == 0 || InpMaxPositions < 1 ||
      InpFastEMAPeriod < 1 || InpSlowEMAPeriod <= InpFastEMAPeriod ||
      InpRSIPeriod < 1 || InpATRPeriod < 1 ||
      InpRiskPercent <= 0.0 || InpDailyLossLimitPercent <= 0.0 ||
      InpStopLossATRMultiplier <= 0.0 || InpTakeProfitRiskReward <= 0.0 ||
      InpBreakEvenAtR <= 0.0 || InpTrailingStartAtR <= 0.0 ||
      InpTrailingATRMultiplier <= 0.0 || InpMaxSpreadPoints < 0.0 ||
      InpSlippagePoints < 0 || InpFreeMarginReservePercent < 0.0 ||
      InpFreeMarginReservePercent >= 100.0 ||
      InpBuyRSIMin < 0.0 || InpBuyRSIMax > 100.0 ||
      InpBuyRSIMin > InpBuyRSIMax || InpSellRSIMin < 0.0 ||
      InpSellRSIMax > 100.0 || InpSellRSIMin > InpSellRSIMax)
   {
      Print("Brian Smart Scalper EA: invalid input parameters.");
      return INIT_PARAMETERS_INCORRECT;
   }

   if(!SymbolSelect(InpSymbol, true))
   {
      Print("Brian Smart Scalper EA: could not select symbol ", InpSymbol,
            ". Check the broker's exact symbol suffix/name.");
      return INIT_FAILED;
   }
   if(SymbolInfoDouble(InpSymbol, SYMBOL_POINT) <= 0.0 ||
      SymbolInfoDouble(InpSymbol, SYMBOL_TRADE_TICK_SIZE) <= 0.0)
   {
      Print("Brian Smart Scalper EA: invalid symbol price specification for ", InpSymbol);
      return INIT_FAILED;
   }

   g_fastEmaHandle = iMA(InpSymbol, InpTimeframe, InpFastEMAPeriod, 0, MODE_EMA, PRICE_CLOSE);
   g_slowEmaHandle = iMA(InpSymbol, InpTimeframe, InpSlowEMAPeriod, 0, MODE_EMA, PRICE_CLOSE);
   g_rsiHandle = iRSI(InpSymbol, InpTimeframe, InpRSIPeriod, PRICE_CLOSE);
   g_atrHandle = iATR(InpSymbol, InpTimeframe, InpATRPeriod);

   if(g_fastEmaHandle == INVALID_HANDLE || g_slowEmaHandle == INVALID_HANDLE ||
      g_rsiHandle == INVALID_HANDLE || g_atrHandle == INVALID_HANDLE)
   {
      if(g_fastEmaHandle != INVALID_HANDLE) IndicatorRelease(g_fastEmaHandle);
      if(g_slowEmaHandle != INVALID_HANDLE) IndicatorRelease(g_slowEmaHandle);
      if(g_rsiHandle != INVALID_HANDLE) IndicatorRelease(g_rsiHandle);
      if(g_atrHandle != INVALID_HANDLE) IndicatorRelease(g_atrHandle);
      Print("Brian Smart Scalper EA: indicator initialization failed.");
      return INIT_FAILED;
   }

   g_trade.SetExpertMagicNumber(InpMagicNumber);
   g_trade.SetDeviationInPoints((ulong)InpSlippagePoints);
   g_trade.SetTypeFillingBySymbol(InpSymbol);
   g_lastBarTime = iTime(InpSymbol, InpTimeframe, 0);
   g_lastAction = "Ready";
   UpdateDashboard();
   return INIT_SUCCEEDED;
}

void OnDeinit(const int reason)
{
   if(g_fastEmaHandle != INVALID_HANDLE) IndicatorRelease(g_fastEmaHandle);
   if(g_slowEmaHandle != INVALID_HANDLE) IndicatorRelease(g_slowEmaHandle);
   if(g_rsiHandle != INVALID_HANDLE) IndicatorRelease(g_rsiHandle);
   if(g_atrHandle != INVALID_HANDLE) IndicatorRelease(g_atrHandle);
   Comment("");
}

void OnTick()
{
   ManageOpenPositions();
   if(DailyLossLimitReached())
   {
      UpdateDashboard();
      return;
   }
   if(IsNewBar())
      OpenTrade();
   UpdateDashboard();
}
//+------------------------------------------------------------------+
