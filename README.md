# Brian Smart Scalper EA — MetaTrader 5 Trading Robot

Brian Smart Scalper EA is a configurable **MetaTrader 5 Expert Advisor written in native MQL5**. The file that can place and manage trades is `src/Brian_Smart_Scalper_EA.mq5`.

The HTML pages in this repository are only documentation and download helpers. They are not the trading engine. The robot runs inside MetaTrader 5 after the MQL5 file is compiled in MetaEditor and attached to a chart.

> This release is a rule-based trading EA, not an AI model. It does not promise profitability. Test it in MT5 Strategy Tester and on demo before considering any live use.

## Download the actual EA

- **[Download the MT5 package](Brian_Smart_Scalper_EA_MT5.zip)** — source, documentation, and testing checklist.
- **[Download/open the MQL5 source](src/Brian_Smart_Scalper_EA.mq5)** — the actual Expert Advisor file.
- **[Install in MetaTrader 5](INSTALL_MT5.md)** — exact setup steps.

## What the bot does

The EA evaluates completed candles and can send buy or sell orders through MT5 when its configured conditions pass. It uses fast/slow EMA trend direction, RSI range confirmation, ATR-based stop placement, risk-based position sizing, maximum-position limits, spread filtering, broker permission checks, daily loss protection, break-even management, and ATR trailing stops.

The EA deliberately does not implement martingale sizing, grid trading, unlimited averaging, or loss-recovery multiplication.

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

## Installation

1. Download the package or the `.mq5` file.
2. In MT5 select **File → Open Data Folder**.
3. Open `MQL5/Experts/` and copy in `Brian_Smart_Scalper_EA.mq5`.
4. Open the file in MetaEditor and press **F7**.
5. Continue only when compilation reports **0 errors**.
6. Refresh **Navigator → Expert Advisors** in MT5.
7. Attach the EA to a chart, confirm the exact broker symbol, and enable **Algo Trading**.
8. Begin with a demo account and conservative settings.

The EA uses the standard MQL5 `Trade/Trade.mqh` library and no third-party dependency. MetaEditor compilation is required; this repository cannot compile MQL5 inside GitHub or a normal web browser.

## Strategy and safeguards

Signals use the last fully closed candle. A buy requires fast EMA above slow EMA, close above fast EMA, RSI inside the configured buy range, and buy permission. A sell uses the mirrored conditions. Initial stops are derived from ATR, the target uses the actual entry-to-stop risk, and volume is calculated using equity and `OrderCalcProfit` while respecting broker volume steps and risk budget.

Daily matching-EA realized P/L and floating P/L are tracked. When the configured daily loss cap is reached, the EA blocks new entries and closes only positions matching its symbol and magic number. On netting accounts, the EA requires the configured symbol to be flat before opening a trade because MT5 merges same-symbol exposure.

## Testing

Use **View → Strategy Tester**, select `Brian_Smart_Scalper_EA`, choose the intended symbol and timeframe, and select **Every tick based on real ticks** when available. Include realistic spread, commission, swaps, and slippage. Test long and short cases, low-equity risk sizing, spread rejection, broker stop/freeze levels, daily-loss closing, and terminal restarts.

Review drawdown, sample size, profit factor, average trade, rejected orders, and out-of-sample behavior—not only net profit. See [tests/checklist.md](tests/checklist.md).

## Repository layout

```text
.
├── Brian_Smart_Scalper_EA_MT5.zip  # Downloadable EA package
├── INSTALL_MT5.md                  # MT5 installation guide
├── src/Brian_Smart_Scalper_EA.mq5  # Actual trading robot
├── docs/                            # Strategy and parameter notes
├── tests/                           # QA checklist
└── HTML pages                      # Documentation/download helpers only
```

## Risk notice

Forex and leveraged derivatives trading involve substantial risk of loss. This software is for educational research and testing, not financial advice. No profitability, accuracy, or execution result is guaranteed. Backtests are sensitive to data quality, spread modeling, commission, swaps, slippage, latency, liquidity, broker rules, and overfitting. Validate the source and settings independently and never risk money you cannot afford to lose.

## License

Released under the MIT License. See [LICENSE](LICENSE).
