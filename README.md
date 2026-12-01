# Brian Smart Scalper EA

Brian Smart Scalper EA is a configurable, rule-based Expert Advisor for MetaTrader 5 (MT5), written from scratch in MQL5. It combines EMA trend direction, RSI confirmation, ATR volatility controls, candlestick/momentum confirmation, and conservative trade management.

This project is designed for compilation, demo testing, strategy-tester experimentation, and future development. It does not promise profits and it does not use martingale, grid trading, unlimited averaging, or loss-recovery multiplication.

## Features

- Configurable fast and slow EMA trend filter.
- RSI-based directional confirmation.
- ATR-based volatility filter, stops, targets, and risk sizing.
- Closed-candle and momentum confirmation.
- Fixed-lot or percentage-risk position sizing.
- Daily profit, daily loss, maximum trade, and drawdown protections.
- Break-even and step-based trailing stop management.
- Spread, weekday, Friday cutoff, and trading-session filters.
- Duplicate-trade protection by symbol and magic number.
- Buy, sell, and automatic-trading controls.
- On-chart dashboard showing account, market, risk, trend, and position state.
- MT5 Strategy Tester-compatible lifecycle and indicator handles.
- Broker stop-level and volume-step normalization.
- Diagnostic error messages from CTrade retcodes.

## Repository layout

```text
Brian-Smart-Scalper-EA/
├── README.md
├── LICENSE
├── .gitignore
├── docs/
│   ├── strategy.md
│   └── parameters.md
├── src/
│   └── Brian_Smart_Scalper_EA.mq5
├── tests/
│   ├── README.md
│   └── checklist.md
└── screenshots/
    └── .gitkeep
```

## Trading strategy overview

On the selected timeframe, the EA evaluates the last completed candle. A buy setup requires the fast EMA to be above the slow EMA and rising, RSI to be at or above the configurable buy level, and the completed candle to be bullish, closing above the prior candle while meeting the minimum body-to-ATR ratio. A sell setup is the mirrored condition.

The EA evaluates only on a new bar, which reduces repeated signals on the same candle. It applies spread and session filters before sending an order. Stop-loss and take-profit distances can be fixed in points or derived from ATR multipliers.

This is a deliberately simple, inspectable baseline rather than a claim of predictive superiority. Users should optimize cautiously and avoid curve-fitting.

## Risk management

The default risk mode calculates volume from account balance, `RiskPercent`, and the estimated monetary loss at the stop. The lot is normalized to broker volume limits and capped by `MaxLot`. Fixed-lot mode is available for controlled experiments.

Trading is blocked when any configured daily P/L limit, daily trade limit, or balance-to-equity drawdown threshold is reached. Existing positions can optionally be closed when a daily limit is reached. Break-even and trailing management operate only on positions matching the configured symbol and magic number.

The drawdown guard in this baseline compares current equity with current balance. For production use, consider extending it with a persisted high-water mark and portfolio-level controls.

## Installation

1. Install MetaTrader 5 and open MetaEditor.
2. Copy `src/Brian_Smart_Scalper_EA.mq5` to the terminal's `MQL5/Experts/` directory, or open it from this repository and save it there.
3. Compile with **F7** in MetaEditor.
4. Resolve any broker-specific warnings or constraints shown by the terminal journal.
5. Attach the EA to a chart and enable Algo Trading.
6. Start with a demo account and conservative risk settings.

The EA uses only standard MQL5 library functionality (`Trade/Trade.mqh`) and does not require third-party dependencies.

## Configuration guide

The inputs are grouped into General, Trend and Entry Model, Stops and Position Sizing, Account Protections, Trade Management, Filters, and Dashboard.

Important controls include:

- `InpTimeframe`: signal timeframe; the chart timeframe does not need to match.
- `InpRiskPercent`: percentage of balance risked per trade when risk-based sizing is enabled.
- `InpFixedLot`: fixed volume when risk-based sizing is disabled.
- `InpUseATRStops`, `InpATRStopMultiplier`, and `InpATRTargetMultiplier`: volatility-adaptive exits.
- `InpMaxSpreadPoints`: maximum spread accepted before a new trade.
- `InpMaxTradesPerDay`: maximum entry deals for this symbol and magic number.
- `InpDailyProfitLimit`, `InpDailyLossLimit`, and `InpMaxDrawdownPercent`: account protections.
- `InpUseBreakEven` and `InpUseTrailingStop`: position management switches.

Check the broker's symbol contract specifications, point size, minimum lot, lot step, stop level, trading hours, and commission before selecting values.

## Backtesting guide

1. Open **View → Strategy Tester** in MT5.
2. Select `Brian_Smart_Scalper_EA` and a liquid symbol.
3. Use **Every tick based on real ticks** where available.
4. Test a sufficiently long period that includes different volatility regimes.
5. Include realistic spread, commission, swaps, and execution assumptions.
6. Start with fixed settings and a small number of deliberate parameter changes.
7. Review drawdown, trade count, average trade, profit factor, recovery factor, and out-of-sample behavior.
8. Validate promising settings on a separate period and then on demo forward testing.

Do not optimize only for net profit. A parameter set with too few trades or unstable out-of-sample behavior is not reliable evidence.

## Demo testing recommendations

Run the EA on a demo account for several weeks across the intended symbols and sessions. Keep a journal of spread, slippage, rejected orders, stop modifications, and differences between tester and live execution. Begin with risk below the intended production level, and disable auto trading if the dashboard shows unexpected behavior.

## Limitations and risk disclaimer

Forex and leveraged derivatives trading involve substantial risk of loss. This software is provided for educational and research purposes and is not financial advice. No profitability, accuracy, or execution result is guaranteed. Backtests can be affected by data quality, spread modeling, commissions, slippage, latency, liquidity, broker rules, and overfitting.

The EA is not a high-frequency system and cannot control broker execution or market gaps. Users are responsible for validating code, settings, account suitability, and local regulatory obligations before any live use. Never risk money you cannot afford to lose.

## License

Released under the MIT License. See [LICENSE](LICENSE).
