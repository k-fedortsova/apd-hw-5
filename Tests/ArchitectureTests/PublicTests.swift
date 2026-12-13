import XCTest
import CartDomain
import CatalogData
import ShoppingApp

final class PublicTests: XCTestCase {
    private let apple = Product(id: "a", name: "Apple", priceCents: 125)
    private func json(_ products: [Product]) throws -> Data { try JSONEncoder().encode(products) }

    func testAddingSameProductIncrementsQuantityAndSubtotal() throws {
        var cart = Cart()
        try cart.add(apple)
        try cart.add(apple)
        XCTAssertEqual(cart.lines, [CartLine(product: apple, quantity: 2)])
        XCTAssertEqual(try cart.subtotalCents(), 250)
    }

    func testCartOrderRemovalAndReaddition() throws {
        var cart = Cart()
        let tea = Product(id: "b", name: "Tea", priceCents: 340)
        try cart.add(apple)
        try cart.add(tea)
        try cart.remove(id: "a")
        XCTAssertEqual(cart.lines.map(\.product.id), ["b"])
        try cart.add(apple)
        XCTAssertEqual(cart.lines.map(\.product.id), ["b", "a"])
        try cart.remove(id: "b")
        XCTAssertEqual(cart.lines.map(\.product.id), ["a"])
    }

    func testInvalidAddsDoNotMutateCart() throws {
        var cart = Cart()
        try cart.add(apple)
        let original = cart.lines
        let invalidProducts = [
            Product(id: "", name: "Name", priceCents: 1),
            Product(id: "x", name: "", priceCents: 1),
            Product(id: "x", name: "Name", priceCents: -1),
            Product(id: "a", name: "Different product", priceCents: 125)
        ]
        for product in invalidProducts {
            XCTAssertThrowsError(try cart.add(product)) { XCTAssertEqual($0 as? CartError, .invalidProduct) }
            XCTAssertEqual(cart.lines, original)
        }
        // Whitespace-only names and a zero price are valid by contract
        try cart.add(Product(id: "zero", name: "   ", priceCents: 0))
        XCTAssertEqual(try cart.subtotalCents(), 125)
    }

    func testUnknownRemovalDoesNotMutateCart() throws {
        var cart = Cart()
        try cart.add(apple)
        let original = cart.lines
        XCTAssertThrowsError(try cart.remove(id: "missing")) { XCTAssertEqual($0 as? CartError, .unknownProduct) }
        XCTAssertEqual(cart.lines, original)
    }

    func testSubtotalOverflowIsReported() throws {
        var cart = Cart()
        try cart.add(Product(id: "large", name: "Large", priceCents: Int.max))
        try cart.add(Product(id: "one", name: "One", priceCents: 1))
        XCTAssertThrowsError(try cart.subtotalCents()) { XCTAssertEqual($0 as? CartError, .overflow) }
    }

    func testLocalCatalogDecodesAndPreservesOrder() throws {
        let products = [apple, Product(id: "b", name: "Tea", priceCents: 340)]
        let catalog = LocalCatalog(data: try json(products))
        XCTAssertEqual(try catalog.load(), products)
    }

    func testLocalCatalogPropagatesMalformedJSON() {
        XCTAssertThrowsError(try LocalCatalog(data: Data("not-json".utf8)).load())
    }

    func testRemoteCatalogFetchesExactlyOncePerLoad() throws {
        var calls = 0
        let expected = [apple]
        let catalog = RemoteCatalog {
            calls += 1
            return try self.json(expected)
        }
        XCTAssertEqual(try catalog.load(), expected)
        XCTAssertEqual(calls, 1)
        XCTAssertEqual(try catalog.load(), expected)
        XCTAssertEqual(calls, 2)
    }

    func testRemoteCatalogPropagatesTransportAndDecodingErrors() {
        enum Failure: Error { case transport }
        let transportFailure = RemoteCatalog { throw Failure.transport }
        XCTAssertThrowsError(try transportFailure.load())
        let decodingFailure = RemoteCatalog { Data("{}".utf8) }
        XCTAssertThrowsError(try decodingFailure.load())
    }

    func testShopLoadsCatalogAndUpdatesCart() throws {
        let source = LocalCatalog(data: try json([apple]))
        let shop = Shop(source: source)
        XCTAssertEqual(shop.catalogState, .idle)
        XCTAssertTrue(shop.cart.lines.isEmpty)
        shop.reload()
        XCTAssertEqual(shop.catalogState, .loaded([apple]))
        try shop.add(id: "a")
        XCTAssertEqual(shop.cart.lines, [CartLine(product: apple, quantity: 1)])
        shop.reload()
        XCTAssertEqual(shop.cart.lines, [CartLine(product: apple, quantity: 1)])
        try shop.remove(id: "a")
        XCTAssertTrue(shop.cart.lines.isEmpty)
    }

    func testShopSetsLoadingBeforeCallingSourceAndFailsCleanly() {
        enum Failure: Error { case load }
        var shop: Shop!
        let source = RemoteCatalog {
            XCTAssertEqual(shop.catalogState, .loading)
            throw Failure.load
        }
        shop = Shop(source: source)
        shop.reload()
        XCTAssertEqual(shop.catalogState, .failed)
        XCTAssertThrowsError(try shop.add(id: "a")) { XCTAssertEqual($0 as? CartError, .unknownProduct) }
        XCTAssertTrue(shop.cart.lines.isEmpty)
    }

    func testShopAddFromIdleAndRemoveUnknownThrowUnknownProduct() {
        let shop = Shop(source: LocalCatalog(data: Data("[]".utf8)))
        XCTAssertThrowsError(try shop.add(id: "a")) { XCTAssertEqual($0 as? CartError, .unknownProduct) }
        XCTAssertThrowsError(try shop.remove(id: "a")) { XCTAssertEqual($0 as? CartError, .unknownProduct) }
    }

    func testCheckoutDiscountAndValidation() throws {
        struct FixedDiscount: DiscountStrategy {
            let amount: Int
            func discountCents(for subtotalCents: Int) -> Int { amount }
        }
        var cart = Cart()
        try cart.add(apple)
        XCTAssertEqual(try checkoutTotal(cart: cart, strategy: FixedDiscount(amount: 25)), 100)
        for invalid in [-1, 126] {
            XCTAssertThrowsError(try checkoutTotal(cart: cart, strategy: FixedDiscount(amount: invalid))) {
                XCTAssertEqual($0 as? CheckoutError, .invalidDiscount)
            }
        }
    }
}
