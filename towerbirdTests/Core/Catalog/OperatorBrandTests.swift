import Testing
@testable import towerbird

struct OperatorBrandTests {
    private func brand(color: String?) -> Brand {
        Brand(id: 1, name: "Brand", color: color, logo: nil)
    }

    @Test func aCatalogBrandKeepsItsColor() {
        #expect(OperatorBrand(brand: brand(color: "#123456")).hex == 0x123456)
        #expect(OperatorBrand(brand: brand(color: "123456")).hex == 0x123456)
    }

    @Test func aBrandWithoutAUsableColorTakesTheNeutralGrayOfOther() {
        #expect(OperatorBrand(brand: brand(color: nil)).hex == OperatorBrand.other.hex)
        #expect(OperatorBrand(brand: brand(color: "#12345")).hex == OperatorBrand.other.hex)
        #expect(!OperatorBrand(brand: brand(color: nil)).isOther)
        #expect(OperatorBrand.other.isOther)
    }
}
