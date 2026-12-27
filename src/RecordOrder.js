.pragma library

// Legacy records without a time retain reverse insertion order within a day.
function newest(records, completedLast) {
    return records.map((record, index) => ({record: record, index: index})).sort(function(a, b) {
        if (completedLast && !!a.record._done !== !!b.record._done)
            return a.record._done ? 1 : -1;
        const dayA = a.record.date || a.record.month || (a.record.createdAt || "").slice(0, 10);
        const dayB = b.record.date || b.record.month || (b.record.createdAt || "").slice(0, 10);
        const dateOrder = dayB.localeCompare(dayA);
        if (dateOrder) return dateOrder;
        // Compare complete creation instants, including the UTC date, across
        // midnight; explicit record times take precedence when supplied.
        if (!a.record.time && !b.record.time && a.record.createdAt && b.record.createdAt) {
            const instantOrder = b.record.createdAt.localeCompare(a.record.createdAt);
            if (instantOrder) return instantOrder;
        }
        const timeA = a.record.time || (a.record.createdAt || "").slice(11, 23);
        const timeB = b.record.time || (b.record.createdAt || "").slice(11, 23);
        return timeB.localeCompare(timeA) || (b.record.createdAt || "").localeCompare(a.record.createdAt || "") || b.index - a.index;
    }).map(item => item.record);
}
