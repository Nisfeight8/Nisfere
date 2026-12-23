.pragma library

// Moving through a grid with the arrows: dx is -1, 0 or 1 across, dy the
// same down. Across, it goes on into the row before or after. Down to a
// row that is shorter than this column, it goes to the last one; past the
// first or the last row, it stays. Returns the new index.
function move(index, count, columns, dx, dy) {
    if (count <= 0)
        return 0;
    if (dx !== 0)
        return Math.max(0, Math.min(count - 1, index + dx));
    const target = index + dy * columns;
    if (target < 0)
        return index;
    if (target >= count) {
        const lastRow = Math.floor((count - 1) / columns);
        return Math.floor(index / columns) < lastRow ? count - 1 : index;
    }
    return target;
}
