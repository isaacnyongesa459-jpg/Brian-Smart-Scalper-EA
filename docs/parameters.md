# Parameter Reference

| Group | Input | Purpose |
|---|---|---|
| General | `InpMagicNumber` | Identifies positions owned by this EA. |
| General | `InpTimeframe` | Timeframe used for indicators and signals. |
| General | `InpAllowBuy`, `InpAllowSell` | Direction switches. |
| General | `InpAutoTrading` | Master entry switch; management remains active. |
| Entry | `InpFastEMAPeriod`, `InpSlowEMAPeriod` | Trend filter periods. |
| Entry | `InpRSIPeriod`, `InpRSIBuyLevel`, `InpRSISellLevel` | Momentum confirmation. |
| Entry | `InpATRPeriod`, `InpMinBodyATRRatio`, `InpMinATRPoints` | Volatility and candle quality filters. |
| Stops | `InpUseATRStops` | Select ATR-derived versus fixed distances. |
| Stops | `InpStopLossPoints`, `InpTakeProfitPoints` | Fixed distances when ATR stops are off. |
| Stops | `InpATRStopMultiplier`, `InpATRTargetMultiplier` | ATR distance multipliers. |
| Sizing | `InpUseRiskBasedLots` | Select risk-based or fixed volume. |
| Sizing | `InpRiskPercent`, `InpFixedLot`, `InpMaxLot` | Volume controls and cap. |
| Protections | `InpDailyProfitLimit`, `InpDailyLossLimit` | Daily closed plus floating P/L guards. |
| Protections | `InpMaxDrawdownPercent` | Balance-to-equity drawdown guard. |
| Protections | `InpMaxTradesPerDay` | Entry deal limit for symbol and magic. |
| Management | `InpUseBreakEven` | Enable break-even stop movement. |
| Management | `InpUseTrailingStop` | Enable trailing stop movement. |
| Filters | `InpMaxSpreadPoints` | Maximum permitted spread for entries. |
| Filters | `InpSessionStartHour`, `InpSessionEndHour` | Server-time trading window. |
| Filters | `InpAvoidFridayLate`, `InpFridayCutoffHour` | Avoid late-Friday entries. |
| Dashboard | `InpShowDashboard` | Display the chart dashboard. |

All monetary and point assumptions should be validated against the target broker's symbol specification.
