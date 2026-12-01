# Brian Smart Scalper EA

Brian Smart Scalper EA is a configurable MetaTrader 5 Expert Advisor written in native MQL5. This repository version implements the written target requirements for EMA/RSI entries, ATR stops, equity-based position sizing, daily loss protection, break-even, trailing stops, and execution safeguards.

> **Source scope:** The repository initially contained a different EA, and the supplied requirements attachment did not include a separately verifiable original `.mq5` source. This version is implemented from the written rules; exact source-to-source fidelity cannot be confirmed without the original file. The 2-point break-even offset is an explicit implementation assumption because the brief did not provide a numeric offset.

This software is for educational research and testing. It does not promise profits. Backtest and demo-test before any live use.

## Default profile

| Setting | Default |
|---|---:|
| Symbol / timeframe | `EURUSDc` / M5 |
| Magic number | `23112026` |
| Risk per trade | 0.50% of equity |
| Maximum EA positions | 4 |
| Daily loss limit | 3.0% |
| EMA fast / slow | 20 / 50 |
| RSI period; buy / sell ranges | 14; 52–68 / 32–48 |
| ATR period | 14 |
| Stop / target | 1.5 × ATR / 2.0R |
| Break-even / trailing activation | 1.0R / 1.5R |
| ATR trailing distance | 1.0 × ATR |
| Maximum spread / slippage | 25 / 15 points |
| Free-margin reserve | 30% of equity |
| Buy / sell enabled | true / true |

All inputs are configurable. The exact broker symbol may use a different suffix than `EURUSDc`.

## Strategy behavior

Signals are checked once per new bar using the last fully closed candle. A buy requires fast EMA above slow EMA, candle close above fast EMA, RSI within the configured buy range, and BUY enabled. A sell uses the mirrored EMA/close conditions, the configured sell RSI range, and SELL enabled. No additional momentum/candle filter is added.

The initial stop is derived from ATR, with broker minimum stop-distance handling. Take-profit is based on the actual entry-to-stop risk. Risk sizing estimates cash loss with `OrderCalcProfit`, uses equity, respects broker volume minimum/maximum/step, and skips a trade rather than forcing minimum volume if doing so would breach the risk budget. The EA checks margin reserve and symbol/account/terminal trading permissions.

Today's matching EA realized P/L, including recorded deal profit, swap, commission, and fee, is combined with floating profit/loss. When the daily loss cap is reached, the EA stops opening trades and closes only positions matching the configured symbol and magic number. On netting accounts, it requires the configured symbol to be flat before entry. Reserve that symbol exclusively while the EA has a position: MT5 merges same-symbol exposure, so another trader or EA can make owner-level isolation impossible.

## Repository layout

```text
.
├── index.html
├── features.html
├── strategy.html
├── getting-started.html
├── resources.html
├── docs/
│   ├── parameters.md
│   └── strategy.md
├── src/Brian_Smart_Scalper_EA.mq5
└── tests/
    ├── README.md
    └── checklist.md
```

The site is a static HTML/CSS project. It can be deployed as a GitHub Pages root or project site using relative links; offline/PWA features are progressive enhancement and require an HTTPS (or localhost) origin.

## Installation

1. Install MetaTrader 5 and open MetaEditor 5.
2. Copy `src/Brian_Smart_Scalper_EA.mq5` to the terminal's `MQL5/Experts/` directory, or open it in MetaEditor and save it there.
3. Compile with **F7** and review the compiler output. This repository's source has not been compiled in MetaEditor in this environment.
4. Confirm the exact broker symbol exists (the default is `EURUSDc`) and inspect its digits, tick size, volume steps, stops, margin, spread, swaps, and commission.
5. Attach the compiled EA to a chart, review the inputs, and start with a demo account.

The EA uses the standard MQL5 `Trade/Trade.mqh` library and no third-party dependency.

## Strategy Tester checklist

1. Open **View → Strategy Tester**, select `Brian_Smart_Scalper_EA`, and choose the intended symbol and timeframe.
2. Use **Every tick based on real ticks** where available, realistic spread, commission, swaps, and execution assumptions.
3. Test long and short cases, account/symbol permissions, spread rejection, risk sizing under small equity, stop/freeze-level behavior, daily loss closing, and restart recovery.
4. Review drawdown, sample size, profit factor, average trade, rejected orders, and out-of-sample behavior—not only net profit.
5. Validate the chosen settings on demo for several weeks before considering any live trading.

See [tests/checklist.md](tests/checklist.md) for the fuller QA checklist and [docs/parameters.md](docs/parameters.md) for every input and assumption.

## Limitations and risk notice

Forex and leveraged derivatives trading involve substantial risk of loss. The software is supplied for educational and research use only and is not financial advice. No profitability, accuracy, or execution result is guaranteed. Backtests are sensitive to data quality, spread modeling, commission, swaps, slippage, latency, liquidity, broker rules, and overfitting. The EA cannot control market gaps or broker execution. Users are responsible for validating code, inputs, account suitability, and local regulatory obligations. Never risk money you cannot afford to lose.

## License

Released under the MIT License. See [LICENSE](LICENSE).
Today's matching EA realized P/L, including recorded deal profit, swap, commission, and fee, is combined with floating profit/loss. When the daily loss cap is reached, the EA stops opening trades and closes only positions matching the configured symbol and magic number. On netting accounts, it requires the configured symbol to be flat before entry. Reserve that symbol exclusively while the EA has a position: MT5 merges same-symbol exposure, so another trader or EA can make owner-level isolation impossible.
