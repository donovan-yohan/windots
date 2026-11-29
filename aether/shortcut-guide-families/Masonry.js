// Continuous shortest-column placement. A new card never shifts anything above it.
function pack(entries, columns, width, gap, heightFor) {
    const lanes = Array.from({length: columns}, () => []);
    const bottoms = Array(columns).fill(0);
    const byId = Object.create(null);
    entries.forEach((entry, rank) => {
        let lane = 0;
        for (let i = 1; i < columns; ++i) {
            if (bottoms[i] < bottoms[lane]) lane = i;
        }
        const height = heightFor(entry);
        const tile = {id: entry.id, entry, rank, x: lane * (width + gap), y: bottoms[lane], width, height};
        lanes[lane].push(tile);
        byId[entry.id] = tile;
        bottoms[lane] += height + gap;
    });
    return {lanes, byId, height: Math.max(0, Math.max(...bottoms) - gap)};
}

function windowed(plan, top, bottom) {
    const tiles = [];
    for (const lane of plan.lanes) {
        let low = 0;
        let high = lane.length;
        while (low < high) {
            const mid = (low + high) >>> 1;
            const tile = lane[mid];
            if (tile.y + tile.height <= top) low = mid + 1;
            else high = mid;
        }
        for (let i = low; i < lane.length && lane[i].y < bottom; ++i) tiles.push(lane[i]);
    }
    return tiles.sort((a, b) => a.rank - b.rank);
}

if (typeof module !== 'undefined') module.exports = {pack, windowed};
