# Install Brian Smart Scalper EA in MetaTrader 5

## What this project is

Brian Smart Scalper EA is an Expert Advisor for MetaTrader 5. The file that trades is `src/Brian_Smart_Scalper_EA.mq5`. The HTML pages in this repository are only documentation and download helpers; installing the website does not install or run the trading robot.

This release is a rule-based EA, not an AI model. It uses EMA trend direction, RSI confirmation, ATR stops, risk-based volume calculation, daily loss protection, break-even, trailing stops, spread checks, and broker permission checks.

## Install

1. Download `Brian_Smart_Scalper_EA_MT5.zip` from the repository, or download `src/Brian_Smart_Scalper_EA.mq5` directly.
2. Open MetaTrader 5.
3. Select **File → Open Data Folder**.
4. Open `MQL5/Experts/`.
5. Copy `Brian_Smart_Scalper_EA.mq5` into that folder.
6. Open MetaEditor from MT5, open the file, and press **F7**.
7. Continue only when MetaEditor reports **0 errors**.
8. Return to MT5, open **Navigator → Expert Advisors**, and refresh.
9. Attach the EA to the intended chart and enable **Algo Trading**.
10. Start on a demo account and review the EA inputs before enabling trading.

## Required checks before trading

The default symbol is `EURUSDc`, but brokers may use `EURUSD`, `EURUSDm`, or another suffix. Change `InpSymbol` to the exact symbol shown in Market Watch. Confirm the broker supports the selected timeframe, minimum lot, volume step, stop distance, filling mode, and trading hours.

The EA will intentionally refuse an entry when the spread is too high, the daily loss limit is reached, the risk-based volume is below the broker minimum, the free-margin reserve would be breached, the symbol is not permitted, an existing position conflicts with the account mode, or the signal conditions are not met.

## Tester workflow

Use **View → Strategy Tester**, select the Expert Advisor, choose the target symbol, and use **Every tick based on real ticks** when available. Include realistic spread, commission, swaps, and slippage. Test both directions, restarts, daily-loss behavior, broker stop levels, and low-equity risk sizing. Forward-test on demo before considering any live use.

## Important

The EA source has not been compiled in MetaEditor inside this Linux environment. MetaEditor compilation on your MT5 installation is required before use. This software does not guarantee profit and is not financial advice. Never use live funds until you have independently validated the code and settings.
