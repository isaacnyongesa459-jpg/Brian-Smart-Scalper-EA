# QA Checklist

## Compile and attach

- [ ] Open source in MetaEditor.
- [ ] Compile with zero errors.
- [ ] Confirm indicator handles initialize successfully.
- [ ] Attach to a demo chart and confirm the dashboard appears.
- [ ] Confirm the journal has no repeated initialization or invalid-handle messages.

## Signal behavior

- [ ] Verify the EA evaluates on a new bar, not on every tick.
- [ ] Verify buy and sell switches independently block entries.
- [ ] Verify spread and session filters block entries when conditions fail.
- [ ] Verify duplicate protection blocks a second position when enabled.
- [ ] Verify the magic number isolates EA-owned positions.

## Risk behavior

- [ ] Test fixed-lot mode with the broker's minimum and step volume.
- [ ] Test risk-based mode with a small risk percentage.
- [ ] Confirm volume never exceeds `InpMaxLot`.
- [ ] Confirm daily P/L and trade-count limits stop new entries.
- [ ] Confirm drawdown protection stops new entries.
- [ ] Confirm no martingale, grid, averaging, or volume multiplication occurs.

## Position management

- [ ] Verify break-even activates only after its trigger.
- [ ] Verify trailing stops never widen existing stops.
- [ ] Verify stop distances respect broker stop-level rules.
- [ ] Test both buy and sell management.

## Strategy Tester

- [ ] Use real ticks where available.
- [ ] Include commission, swap, and realistic spread.
- [ ] Test in-sample and out-of-sample periods.
- [ ] Review drawdown and trade count, not only net profit.
- [ ] Re-run with nearby parameters to check stability.
