# Strategy Design Notes

## Signal sequence

The EA runs its entry evaluation once per new bar on the configured signal timeframe. It reads completed candles and indicator values rather than trading on an unfinished candle.

A long setup requires:

1. Fast EMA above slow EMA.
2. Fast EMA not falling relative to the previous completed candle.
3. RSI at or above the buy threshold.
4. A bullish completed candle that closes above the preceding candle.
5. Candle body at least the configured fraction of ATR.
6. ATR above the minimum volatility threshold.
7. Spread, session, daily limits, position, and direction filters to pass.

A short setup mirrors the long setup.

## Exit and management logic

The initial stop-loss and take-profit can be fixed point distances or ATR multiples. After a position reaches the break-even trigger, the stop may move to entry plus a small buffer. After the trailing trigger, the stop follows price at the configured distance and step. Stops are never widened by the EA.

## Explicit exclusions

This EA intentionally does not implement martingale sizing, grid placement, unlimited averaging, hedge recovery, or loss-recovery multiplication. Every trade's volume is either fixed or calculated from the configured risk percentage and stop distance.

## Extension ideas

Future work may add a persisted equity high-water mark, portfolio-level risk, news-event blocking, multi-symbol orchestration, an external optimization harness, and more extensive unit-like testing around indicator and broker edge cases.
