# Strategy Design Notes

## Scope and source availability

This implementation follows the written requirements provided for this repository. The repository initially contained a different EA implementation, and the supplied attachment did not include a separately verifiable original `.mq5` source. Accordingly, this is a recreation from the documented rules, not a verified source-to-source clone. Details not specified in the attachment are labeled as implementation assumptions in the parameter reference.

## Signal sequence

Signals are evaluated on a new bar using the last fully closed candle (shift 1) and its EMA/RSI/ATR values.

A buy setup requires all of the following:

1. BUY is enabled.
2. Fast EMA is above slow EMA.
3. The last fully closed candle closes above the fast EMA.
4. RSI is within the configured buy range (default 52–68 inclusive).

A sell setup requires:

1. SELL is enabled.
2. Fast EMA is below slow EMA.
3. The last fully closed candle closes below the fast EMA.
4. RSI is within the configured sell range (default 32–48 inclusive).

No candle-body, previous-close, EMA-slope, or minimum-ATR entry condition is added by this version.

## Risk, exits, and daily protection

- Risk cash is based on account equity. `OrderCalcProfit` estimates the loss per lot between the current estimated entry and the actual stop price. Volume is floored to the broker's valid step; a position is skipped if safe volume is unavailable or less than minimum lot.
- Initial stop distance is ATR × 1.5 by default, adjusted as needed to satisfy broker stop distance. Take-profit targets 2.0R from entry by default.
- Break-even management begins at 1.0R and adds a small configurable offset (default 2 points; chosen because the brief did not state an exact offset).
- ATR trailing begins at 1.5R and uses ATR × 1.0 by default. Existing protective stops are not loosened, and broker stop/freeze restrictions are checked before modification.
- Today's realized P/L for the matching EA symbol/magic plus open floating profit/loss is compared with 3.0% of estimated day-start account balance. Daily history includes deal profit, swap, commission, and fee; open positions add floating profit and swap. Reaching the limit closes only matching EA positions and prevents new entries.
- The configured symbol/magic is used to isolate managed positions. On netting accounts, new entries are allowed only when the configured symbol has no open position, because the platform merges same-symbol exposure. Reserve that symbol exclusively for this EA while it has a position: if manual trading or another EA adds exposure afterward, MT5 cannot separate the owners' portions of the net position, so automated closing/modification cannot guarantee isolation.

## Broker and terminal safeguards

The EA checks terminal, MQL, account, and symbol trading permissions; selects the configured symbol; applies a spread cap; sets the configured deviation; uses the symbol's supported filling mode; normalizes price to tick size/digits; checks broker volume limits; and preserves the configured free-margin reserve. Broker rules and execution behavior vary; the target terminal remains authoritative.

## Validation

Compile the `.mq5` in MetaEditor 5, inspect compiler output and terminal journals, then use Strategy Tester with realistic spread, commissions, swaps, and tick data. Test both long and short paths, hedging and netting behavior as applicable, rejected orders, stop-level constraints, daily loss protection, restart recovery, and demo forward performance. Backtests and demo results do not guarantee live outcomes.
- The configured symbol/magic is used to isolate managed positions. On netting accounts, new entries are allowed only when the configured symbol has no open position, because the platform merges same-symbol exposure. Reserve that symbol exclusively for this EA while it has a position: if manual trading or another EA adds exposure afterward, MT5 cannot separate the owners' portions of the net position, so automated closing/modification cannot guarantee isolation.
- The configured symbol/magic is used to isolate managed positions. On netting accounts, new entries are allowed only when the configured symbol has no open position, because the platform merges same-symbol exposure. Reserve that symbol exclusively for this EA while it has a position: if manual trading or another EA adds exposure afterward, MT5 cannot separate the owners' portions of the net position, so automated closing/modification cannot guarantee isolation.
