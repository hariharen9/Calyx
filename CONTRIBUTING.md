# Contributing to Calyx

First off, thank you for considering contributing to **Calyx**! Every bug report, feature idea, documentation improvement, and pull request helps make local-first personal productivity better for everyone.

---

## Ground Rules

- **Privacy & FOSS first**: Calyx has zero analytics, zero ads, and zero telemetry. Please never introduce tracking SDKs or mandatory cloud dependencies.
- **Keep FOSS builds working**: Firebase (`google-services.json`) is **strictly optional**. Pure offline/FOSS builds without `android/app/google-services.json` must always compile, test, and run cleanly.
- **Follow the Code of Conduct**: Be welcoming, constructive, and respectful in all issues and PRs. See [CODE_OF_CONDUCT.md](CODE_OF_CONDUCT.md).

---

## Development Setup

### Prerequisites
- **Flutter**: `3.47.0` (see `.fvmrc` if using FVM)
- **Dart**: `3.13.0`
- **JDK**: `17`
- **Android SDK**: `minSdk 26`

### Getting Started
1. Fork and clone the repository:
   ```sh
   git clone https://github.com/hariharen9/Calyx.git
   cd Calyx
   ```
2. Install dependencies:
   ```sh
   flutter pub get
   ```
3. Run static analysis & the full test suite before making changes:
   ```sh
   flutter analyze
   flutter test
   ```
4. Run on an Android device or emulator:
   ```sh
   flutter run
   ```

> **Note on Drift codegen**: If you modify Drift database tables in `lib/data/db/`, regenerate with:
> ```sh
> dart run build_runner build --delete-conflicting-outputs
> ```

---

## Coding Conventions

- **Strict analysis**: `analysis_options.yaml` enables strict casts, inference, and raw types (`flutter_lints`). Zero warnings or errors are required.
- **Theme tokens**: Always use `context.t` (`CalyxTokens`) and `context.tx` (`CalyxText`) rather than hardcoded colors or Material defaults so all four themes (`Calm`, `Focus`, `Editorial`, `Friendly`) stay consistent.
- **Testability**: Read time via `clockProvider` (`clock.now()`) rather than `DateTime.now()` directly so tests remain deterministic.
- **Tests**: Add or update unit/widget tests in `test/` for any bug fix or new behavior. Make sure any Drift-backed widget test disposes cleanly (`await tester.pumpWidget(const SizedBox.shrink()); await tester.pump(const Duration(milliseconds: 10));`).

---

## Submitting a Pull Request

1. Create a descriptive branch (`feat/...`, `fix/...`, `docs/...`).
2. Keep commits focused and clear.
3. Run `flutter analyze` and `flutter test` and confirm all checks pass.
4. Open a Pull Request using the PR template and link any related issue.

## License

By contributing to Calyx, you agree that your contributions will be licensed under the **Apache License 2.0** ([LICENSE](LICENSE)).
