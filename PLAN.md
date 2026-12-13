# Plan
## Scope
Implement the published contract for the modular shopping-cart package, including the optional discount-strategy bonus. Preserve the required public declarations and the three graded module names.

## Module responsibilities
- **CartDomain:** immutable `Product`, ordered cart lines, validation, quantity changes, checked integer-cent arithmetic, and checkout discount validation.
- **CatalogData:** the `CatalogSource` abstraction plus local JSON and injected-fetch catalog implementations. This module depends on `CartDomain`.
- **ShoppingApp:** retain an injected catalog source, expose catalog loading state, and coordinate catalog lookups with cart operations. This module depends on both lower-level modules.
- **ShopDemo:** keep the supplied SwiftUI shell as a thin consumer of the public interfaces.

## Implementation milestones
1. Correct the SwiftPM target dependency graph while retaining the demo and architecture-test targets.
2. Implement cart add/remove semantics, stable first-addition order, product validation, and overflow-safe totals.
3. Implement local and injected remote JSON catalog loading with errors propagated unchanged.
4. Implement shop reload states and cart operations without coupling cart contents to catalog reloads.
5. Implement and test the optional injected discount strategy.
6. Run the package tests and inspect the dumped package manifest for the required direct dependencies.

## Acceptance checks
- `swift test` passes, including tests for normal behavior, failure atomicity, JSON decoding, injected fetch counts, loading-state visibility, and checkout discounts.
- `swift package dump-package` reports exactly: no direct target dependencies for `CartDomain`; `CartDomain` for `CatalogData`; and `CartDomain` plus `CatalogData` for `ShoppingApp`.
- `README.md`, `PLAN.md`, and `AGENT_WORKLOG.md` are present and non-empty.
