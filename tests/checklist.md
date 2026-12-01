# QA Checklist

This is a manual validation plan, not evidence that MetaEditor compilation or Strategy Tester runs have already succeeded. Record terminal build, broker, symbol, timeframe, inputs, spread/commission/swap assumptions, date range, and tester quality for each run.

## Compile and initialize

- [ ] Open `src/Brian_Smart_Scalper_EA.mq5` in MetaEditor 5 and compile with zero errors; investigate every warning.
- [ ] Confirm `EURUSDc` exists at the broker or set `InpSymbol` to its exact symbol name.
- [ ] Confirm all four indicator handles initialize and are released on removal.
- [ ] Attach in demo and verify the dashboard and journal output.
- [ ] Confirm terminal, MQL, account, and symbol trade-permission checks behave as expected.

## Signal behavior

- [ ] Verify signals are evaluated only once on a new bar and use the last fully closed candle.
- [ ] Buy: confirm fast EMA > slow EMA, closed candle close > fast EMA, RSI inside configured buy interval, BUY enabled.
- [ ] Sell: confirm fast EMA < slow EMA, closed candle close < fast EMA, RSI inside configured sell interval, SELL enabled.
- [ ] Test RSI values on both interval boundaries and just outside them.
- [ ] Confirm disabled buy/sell direction independently blocks that side.
- [ ] Confirm no extra EMA-slope, candle-body, previous-close, or minimum-ATR entry condition is applied.

## Risk and execution safeguards

- [ ] Verify risk volume uses account equity and estimated cash loss between entry and actual stop using `OrderCalcProfit`.
- [ ] Confirm volume is floored to broker step and never forced to minimum if that would exceed the risk budget.
- [ ] Test under-minimum/invalid sizing: the EA should skip the trade, not switch to fixed/minimum lot.
- [ ] Verify initial stop is 1.5 × ATR by default and take-profit is 2.0R, subject to broker stop levels.
- [ ] Verify max spread 25 points, deviation 15 points, symbol filling mode, and free-margin reserve of 30%.
- [ ] Verify max 4 matching EA positions on hedging accounts.
- [ ] On netting accounts, verify no trade opens if any position exists on the configured symbol.
- [ ] Confirm unrelated symbols/magic numbers and manual trades are not closed or modified.

## Daily loss and position management

- [ ] Confirm server-day historical P/L includes matching symbol/magic deal profit, swap, commission, and fees.
- [ ] Confirm floating P/L is included in the EA's daily threshold.
- [ ] Simulate/replay loss reaching 3% of the estimated day-start balance; ensure new entries stop and only matching EA positions are closed.
- [ ] Verify break-even activation at 1.0R and its configured small offset.
- [ ] Verify ATR trailing starts at 1.5R, uses ATR × 1.0, and never loosens an existing stop.
- [ ] Test stop/freeze-level restrictions on modifications and check rejection diagnostics.
- [ ] Restart terminal with an open position and confirm initial R is recovered from terminal global variables or entry history where available.

## Strategy Tester and demo

- [ ] Use every-tick real ticks where available, with realistic spread, commission, swaps, and slippage.
- [ ] Test different volatility regimes and separate in-sample/out-of-sample periods.
- [ ] Review trade count, drawdown, average trade, profit factor, rejected orders, and execution behavior—not only net profit.
- [ ] Repeat promising tests with nearby parameter values to identify instability.
- [ ] Demo forward-test for several weeks before considering any live deployment.
