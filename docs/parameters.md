# Parameter Reference

These are the configurable input defaults in `src/Brian_Smart_Scalper_EA.mq5`. The provided specification did not include the separate original `.mq5` source or specify every implementation detail (for example, the break-even buffer); see [scope and assumptions](strategy.md).

| Group | Input | Default | Purpose |
|---|---|---:|---|
| General | `InpSymbol` | `EURUSDc` | Symbol used for signals and trading; broker suffixes may differ. |
| General | `InpTimeframe` | `PERIOD_M5` | Timeframe used for indicators and completed-candle signals. |
| General | `InpMagicNumber` | `23112026` | Identifies EA orders/positions. |
| General | `InpMaxPositions` | `4` | Maximum EA positions for the configured symbol and magic number. |
| General | `InpAllowBuy`, `InpAllowSell` | `true`, `true` | Enable each direction independently. |
| Indicators | `InpFastEMAPeriod`, `InpSlowEMAPeriod` | `20`, `50` | EMA trend direction. |
| Indicators | `InpRSIPeriod` | `14` | RSI period. |
| Indicators | `InpBuyRSIMin`, `InpBuyRSIMax` | `52`, `68` | Inclusive buy confirmation range. |
| Indicators | `InpSellRSIMin`, `InpSellRSIMax` | `32`, `48` | Inclusive sell confirmation range. |
| Indicators | `InpATRPeriod` | `14` | ATR period for stop and trailing distance. |
| Risk | `InpRiskPercent` | `0.50` | Percentage of account equity risked per trade. |
| Protection | `InpDailyLossLimitPercent` | `3.0` | Daily loss as a percentage of estimated account balance at server-day start. Reaching it blocks entries and closes this EA's positions for the configured symbol. |
| Stops | `InpStopLossATRMultiplier` | `1.5` | Initial stop distance as an ATR multiple. |
| Targets | `InpTakeProfitRiskReward` | `2.0` | Take-profit risk/reward multiple from the entry-to-stop distance. |
| Management | `InpBreakEvenAtR` | `1.0` | Profit multiple at which break-even management may start. |
| Management | `InpBreakEvenOffsetPoints` | `2.0` | Explicit implementation assumption: small buffer beyond entry; the written spec did not give an exact offset. |
| Management | `InpTrailingStartAtR` | `1.5` | Profit multiple at which ATR trailing may start. |
| Management | `InpTrailingATRMultiplier` | `1.0` | ATR trailing distance multiplier. |
| Filters | `InpMaxSpreadPoints` | `25` | Maximum spread accepted for new entries, in broker points. |
| Execution | `InpSlippagePoints` | `15` | Maximum deviation passed to the trade library, in points. |
| Margin | `InpFreeMarginReservePercent` | `30` | Equity percentage that must remain free after estimated order margin. |
| Dashboard | `InpShowDashboard` | `true` | Show on-chart status text. |
| Diagnostics | `InpPrintDiagnostics` | `true` | Print operational and trade-error messages. |

## Safety behavior

- Risk volume uses `OrderCalcProfit` for one lot at the estimated entry and actual stop price, then floors to the broker's volume step. It never forces minimum lot when that would exceed the risk budget; unsafe calculations skip the entry.
- Prices are normalized to the symbol's tick size and digits. Initial and modified stops respect broker stop/freeze levels where available.
- The daily baseline is estimated from current balance less all account deal cashflows recorded since the broker/server day began. The EA's daily P/L filters those deals by symbol and magic number, then adds its matching open positions' floating profit and swap. Entry commissions/fees recorded today are included.
- On hedging accounts the EA can manage multiple matching positions. On netting accounts it will not open if any position already exists on the configured symbol. Reserve that symbol exclusively while this EA has exposure: if another actor later trades it, MT5 merges the exposure and the EA cannot guarantee isolation of the owners' portions.
- `EURUSDc` is broker-specific. Change `InpSymbol` to the exact available symbol if needed; verify point size, tick size, volume constraints, stops, commissions, swaps, spread, and margin in the target terminal.

## Scope note

The repository originally contained a different EA. The attachment provided a written target specification but no separately verifiable original source, so the current implementation follows those written rules rather than claiming source-to-source equivalence. Compile in MetaEditor and validate in Strategy Tester before demo-forward-testing.
- On hedging accounts the EA can manage multiple matching positions. On netting accounts it will not open if any position already exists on the configured symbol. Reserve that symbol exclusively while this EA has exposure: if another actor later trades it, MT5 merges the exposure and the EA cannot guarantee isolation of the owners' portions.
- On hedging accounts the EA can manage multiple matching positions. On netting accounts it will not open if any position already exists on the configured symbol. Reserve that symbol exclusively while this EA has exposure: if another actor later trades it, MT5 merges the exposure and the EA cannot guarantee isolation of the owners' portions.
