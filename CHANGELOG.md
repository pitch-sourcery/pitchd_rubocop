# Changelog

All notable changes to this project are documented in this file. The format is
based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/).

## [0.2.0] - 2026-12-13

### Fixed

- **The documented `inherit_gem` order switched most of `rubocop-pitchd.yml`
  off.** RuboCop puts each gem in `inherit_gem` ahead of the ones already
  listed, so the gem listed first wins. With omakase listed first, as the
  README said, its department switches (`Rails`, `Lint`, `Naming`, `Style`,
  `Layout`) turned off every cop in those departments that the layer enables.
  The `Pitchd/` and spec cops were unaffected. The README now lists
  `pitchd_rubocop` first and omakase last, and a spec loads both orders. An app
  that fixes its order will see the borrowed cops report for the first time.

### Added

- 28 cops, all on by default: `Pitchd/PerformNow`,
  `Pitchd/JobRecordArgument`, `Pitchd/RaiseNotAuthorized`,
  `Pitchd/AuthorizeInBeforeAction`, `Pitchd/NegativePolicyMethod`,
  `Pitchd/SetterStyleMethod`, `Pitchd/BangWithoutCounterpart`,
  `Pitchd/ConcernName`, `Pitchd/ResultObject`, `Pitchd/BooleanColumnPrefix`,
  `Pitchd/TimestampColumnSuffix`, `Pitchd/NonConcurrentIndex`,
  `Pitchd/ManualPreloader`, `Pitchd/CacheDeleteInCallback`,
  `Pitchd/TimeoutBlock`, `Pitchd/FrameworkInternals`, `Pitchd/FrameworkPatch`,
  `Pitchd/DomainReflection`, `Pitchd/ConcernBranchesOnIncluder`,
  `Pitchd/VagueMethodName`, `Pitchd/StubConst`, `Pitchd/ControllerSpec`,
  `Pitchd/UtilityClassAssertion`, `Pitchd/SystemSpecWithoutInteraction`,
  `Pitchd/UpcasedTextAssertion`, `Pitchd/TodoComment`,
  `Pitchd/ArrangeActAssertComment`, and `Pitchd/UnprocessableEntity`
  (autocorrects `:unprocessable_entity`, which `Rails/HttpStatus` leaves alone).
  An app with existing code that breaks these conventions will see offences on
  upgrade.
- The migration cops take `CheckedSince`, a migration version. Older
  migrations are history and are not checked. It defaults to 2026-12-13.
- `Style/DisableCopsWithinSourceCodeDirective` in `rubocop-pitchd.yml`, and
  `RSpec/ImplicitSubject` with `EnforcedStyle: disallow` outside
  `spec/policies/` in `rubocop-pitchd-rspec.yml`.

### Changed

- `Layout/ClassStructure` puts scopes before callbacks.
- `Rails/I18nLazyLookup` enforces the `explicit` style: controllers use
  absolute keys, so a flash key can be found by searching for it.

## [0.1.1] - 2026-12-09

### Fixed

- `Pitchd/RouteWithoutAction` no longer reports a missing controller for a
  resource that routes no action, such as a parent declared with `only: []`.
  The resources nested inside it are still checked.
- `Pitchd/RouteWithoutAction` counts a resource's own `module:` once when the
  resource has a block. It resolved `resources :x, module: :m do … end` to
  `M::M::XController`.
- `Pitchd/DeepNestedResources` counts id levels: a singular `resource` adds no
  `:id` to the URL, so it no longer counts as a level of nesting, as a leaf or
  as an enclosing block. The message now reads "Nested N id levels deep".

## [0.1.0] - 2026-11-15

### Added

- **The `Pitchd/` cop department** — 26 cops for Rails conventions no existing
  cop covers: service objects, non-REST controller actions, enqueueing inside a
  transaction, view specs, `sleep` in specs, policy and mailer shape, and the
  cross-file checks that need RuboCop's project index. Each offence states the
  problem and the fix. Defaults and path scoping live in `config/default.yml`.
- **Four config layers** for `inherit_gem`, in increasing strictness:
  `rubocop.yml` (a thin layer over omakase), `rubocop-pitchd.yml` (the Pitchd
  cops plus the existing cops that encode the same conventions; needs
  `rubocop-rails >= 2.29`), `rubocop-pitchd-rspec.yml` (needs `rubocop-rspec`,
  `rubocop-rspec_rails`, `rubocop-capybara`, and `rubocop-factory_bot`), and
  `rubocop-pitchd-index.yml` (needs RuboCop >= 1.89 and `rubydex`).
