struct ScrollShotOverlap {
    struct Alignment {
        let displacement: Int
        let footer: Int
    }

    let previous: [UInt8]
    let current: [UInt8]
    let height: Int

    private var rowBytes: Int { previous.count / height }

    func align(knownFooter: Int?) -> Alignment? {
        let top = stationaryInset(fromBottom: false)
        let bottom = knownFooter ?? stationaryInset(fromBottom: true)
        guard bottom == 0 || matchesBand(oldStart: height - bottom, newStart: height - bottom, rows: bottom)
        else { return nil }
        let limit = (height - top - bottom) * 3 / 4
        var displacement: Int?
        for shift in -limit...limit where shift != 0 && matches(displacement: shift, top: top, bottom: bottom) {
            guard shift > 0, displacement == nil else { return nil }
            displacement = shift
        }
        return displacement.map { Alignment(displacement: $0, footer: bottom) }
    }

    func matches(displacement: Int, top: Int = 0, bottom: Int = 0) -> Bool {
        let rows = height - top - bottom - abs(displacement)
        guard rows >= 2 else { return false }
        let oldStart = top + max(0, displacement)
        let newStart = top + max(0, -displacement)
        let half = rows / 2
        return matchesBand(oldStart: oldStart, newStart: newStart, rows: half)
            && matchesBand(oldStart: oldStart + half, newStart: newStart + half, rows: rows - half)
    }

    private func stationaryInset(fromBottom: Bool) -> Int {
        var inset = 0
        var hasDetail = false
        while inset < height / 3 {
            let row = fromBottom ? height - inset - 1 : inset
            guard matchesBand(oldStart: row, newStart: row, rows: 1) else { break }
            hasDetail = hasDetail || containsHorizontalDetail(row: row)
            inset += 1
        }
        return hasDetail ? inset : 0
    }

    private func containsHorizontalDetail(row: Int) -> Bool {
        let start = row * rowBytes
        let required = max(2, rowBytes / 96)
        var edges = 0
        for offset in stride(from: start + 4, to: start + rowBytes, by: 4) {
            let difference =
                abs(Int(previous[offset]) - Int(previous[offset - 4]))
                + abs(Int(previous[offset + 1]) - Int(previous[offset - 3]))
                + abs(Int(previous[offset + 2]) - Int(previous[offset - 2]))
            if difference > 48 { edges += 1 }
            if edges >= required { return true }
        }
        return false
    }

    private func matchesBand(oldStart: Int, newStart: Int, rows: Int) -> Bool {
        let maximumError = rows * rowBytes
        let maximumChanged = maximumError / 400
        var error = 0
        var changed = 0
        for start in 0..<min(8, rows) {
            for row in stride(from: start, to: rows, by: 8) {
                let oldRow = (oldStart + row) * rowBytes
                let newRow = (newStart + row) * rowBytes
                for column in stride(from: 0, to: rowBytes, by: 4) {
                    let old = oldRow + column
                    let new = newRow + column
                    let red = abs(Int(previous[old]) - Int(current[new]))
                    let green = abs(Int(previous[old + 1]) - Int(current[new + 1]))
                    let blue = abs(Int(previous[old + 2]) - Int(current[new + 2]))
                    error += red + green + blue
                    if max(red, green, blue) > 20 { changed += 1 }
                    if error > maximumError || changed > maximumChanged { return false }
                }
            }
        }
        return true
    }
}
