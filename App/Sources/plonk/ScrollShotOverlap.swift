struct ScrollShotOverlap {
    let previous: [UInt8]
    let current: [UInt8]
    let height: Int

    func confirms(downwardDisplacement proposed: Int) -> Bool {
        let limit = height * 3 / 4
        guard proposed > 0, proposed <= limit, matches(displacement: proposed) else { return false }
        // Vision returns one candidate, including when repeating rows can fit more than one.
        for displacement in -limit...limit where displacement != 0 && displacement != proposed {
            if matches(displacement: displacement) { return false }
        }
        return true
    }

    func matches(displacement: Int) -> Bool {
        let rows = height - abs(displacement)
        let oldStart = max(0, displacement)
        let newStart = max(0, -displacement)
        let half = rows / 2
        return matchesBand(oldStart: oldStart, newStart: newStart, rows: half)
            && matchesBand(oldStart: oldStart + half, newStart: newStart + half, rows: rows - half)
    }

    private func matchesBand(oldStart: Int, newStart: Int, rows: Int) -> Bool {
        let rowBytes = previous.count / height
        let maximumError = rows * rowBytes
        let maximumChanged = maximumError / 400
        var error = 0
        var changed = 0
        // Spread the first rows checked across the band to reject wrong offsets quickly.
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
