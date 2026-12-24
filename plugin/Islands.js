.pragma library
// Every bar has its own island. They find each other here, so that a request
// can be handed to the one on the monitor you are looking at.
var list = []
function add(island) { if (list.indexOf(island) < 0) list.push(island) }
function remove(island) { var i = list.indexOf(island); if (i >= 0) list.splice(i, 1) }
