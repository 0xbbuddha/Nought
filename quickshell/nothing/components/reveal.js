.pragma library

// Scrolls the nearest Flickable above `item` just enough to show it:
// what a control does when Tab lands on it below the fold.
function into(item) {
    let f = item ? item.parent : null;
    while (f && f.contentY === undefined)
        f = f.parent;
    if (!f)
        return;
    const p = item.mapToItem(f.contentItem, 0, 0);
    const margin = 40;
    const maxY = Math.max(0, f.contentHeight - f.height);
    if (p.y < f.contentY + margin)
        f.contentY = Math.max(0, p.y - margin);
    else if (p.y + item.height > f.contentY + f.height - margin)
        f.contentY = Math.min(maxY, p.y + item.height - f.height + margin);
}
