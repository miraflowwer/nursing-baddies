import Foundation

func checkBuildOffice() {
    let narrow = Workbook.clean("<cols><col min=\"2\" max=\"3\" width=\"5.0\"/><col min=\"4\" max=\"4\" width=\"8.5\"/></cols><sheetData><row r=\"1\"><c r=\"B1\" s=\"1\" t=\"b\"><v>1</v></c><c r=\"C1\" t=\"b\"><v>0</v></c><c r=\"D1\" t=\"b\"><v>1</v></c></row><row r=\"2\"><c r=\"D2\"><v>42</v></c></row><row r=\"3\"><c r=\"B3\" t=\"b\"><v>0</v></c></row><row r=\"4\"/></sheetData>")
    expect("Workbook.clean ticks narrow TRUE and clears narrow FALSE", narrow.contains("<c r=\"B1\" s=\"1\" t=\"inlineStr\"><is><t>\u{2611}</t></is></c>") && narrow.contains("<c r=\"C1\" t=\"inlineStr\"><is><t>\u{2610}</t></is></c>"))
    expect("Workbook.clean keeps wide boolean and trims empty trailing rows", narrow.contains("<c r=\"D1\" t=\"b\"><v>1</v></c>") && narrow.contains("r=\"2\"") && !narrow.contains("r=\"3\"") && narrow.hasSuffix("</sheetData>"))
    let untouched = "<sheetData><row r=\"1\"><c r=\"A1\"><v>1</v></c></row></sheetData>"
    expect("Workbook.clean leaves sheets without trailing empties unchanged", Workbook.clean(untouched) == untouched)
}
