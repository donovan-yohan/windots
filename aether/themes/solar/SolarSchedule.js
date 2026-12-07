.pragma library

// Match Corner Lamp src/solar.rs at 001d680385e3 (NOAA fractional-year estimate).
// Only the location is read from the lamp. This never drives its playback or hardware.
const secondsPerDay = 86400;
const degrees = Math.PI / 180;

function location(text) {
    if (typeof text !== 'string' || text.length > 128) return null;
    const parts = text.trim().split(',').map(part => part.trim());
    const decimal = /^[+-]?(?:\d+(?:\.\d*)?|\.\d+)(?:e[+-]?\d+)?$/i;
    if (/[\r\n]/.test(text.trim()) || parts.length !== 2 || !parts.every(part => decimal.test(part))) return null;
    const [latitude, longitude] = parts.map(Number);
    return Math.abs(latitude) <= 65 && Math.abs(longitude) <= 180 ? {latitude, longitude} : null;
}

function events(at, site) {
    if (!site || !Number.isFinite(at)) return null;
    const offset = site.longitude * 240;
    const start = Math.floor((at + offset) / secondsPerDay) * secondsPerDay - offset;
    const noon = start + secondsPerDay / 2;
    const latitude = site.latitude * degrees;
    function crossing(sign) {
        let time = noon;
        for (let i = 0; i < 3; ++i) {
            const year = new Date(Math.floor(time) * 1000).getUTCFullYear();
            // Epoch seconds are continuous across DST. UTC calendar controls the NOAA terms.
            const yearStart = new Date(0);
            yearStart.setUTCFullYear(year, 0, 1);
            const yearEnd = new Date(yearStart.getTime());
            yearEnd.setUTCFullYear(year + 1);
            const days = (yearEnd - yearStart) / (secondsPerDay * 1000);
            const angle = 2 * Math.PI / days * ((time - yearStart / 1000) / secondsPerDay - 0.5);
            const s1 = Math.sin(angle), c1 = Math.cos(angle);
            const s2 = Math.sin(2 * angle), c2 = Math.cos(2 * angle);
            const s3 = Math.sin(3 * angle), c3 = Math.cos(3 * angle);
            const equation = 229.18 * (0.000075 + 0.001868 * c1 - 0.032077 * s1 - 0.014615 * c2 - 0.040849 * s2);
            const declination = 0.006918 - 0.399912 * c1 + 0.070257 * s1 - 0.006758 * c2
                + 0.000907 * s2 - 0.002697 * c3 + 0.00148 * s3;
            const hour = (Math.cos(90.833 * degrees) - Math.sin(latitude) * Math.sin(declination))
                / (Math.cos(latitude) * Math.cos(declination));
            if (Math.abs(hour) > 1) return NaN;
            time = noon - 60 * equation + sign * 240 * Math.acos(hour) / degrees;
        }
        return time;
    }
    const rise = crossing(-1), set = crossing(1);
    return start < rise && rise < set && set < start + secondsPerDay ? {start, rise, set} : null;
}

function boundaries({start, rise, set}) {
    const fade = 90 * 60;
    const daylight = Math.min(fade, (set - rise) * 0.4);
    return [rise - Math.min(fade, (rise - start) * 0.85) / 2,
        rise + daylight / 2, set - daylight / 2,
        set + Math.min(fade, (start + secondsPerDay - set) * 0.85) / 2];
}

function slot(at, site) {
    const day = events(at, site);
    if (!day) return -1;
    const [dawn, dayStart, dusk, night] = boundaries(day);
    // The lamp blends continuously; the desktop changes its discrete look at dominance.
    return at < dawn || at >= night ? 3 : at < dayStart ? 0 : at < dusk ? 1 : 2;
}
