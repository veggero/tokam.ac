// A text document: blocks (paragraphs, and figures between them) made of runs of text that look the same. A place in it is
// [block, character]. s: the style of a paragraph, a: what it has differently, r: its runs. Lengths are inches, sizes points.
export const STYLES = () => ({
  Title: { f: "IBM Plex Sans", z: 28, b: 1, below: .32, line: 1.2, next: "Subtitle", keep: 1 }, Subtitle: { f: "IBM Plex Sans", z: 15, below: .28, line: 1.2, next: "Body Text" },
  "Heading 1": { f: "IBM Plex Sans", z: 19, b: 1, c: "#0a4536", above: .22, below: .1, line: 1.15, level: 1, next: "Body Text", keep: 1 }, "Heading 2": { f: "IBM Plex Sans", z: 14, b: 1, above: .14, below: .07, line: 1.15, level: 2, next: "Body Text", keep: 1 }, "Heading 3": { f: "IBM Plex Sans", z: 12, b: 1, above: .1, below: .05, line: 1.15, level: 3, next: "Body Text", keep: 1 },
  "Body Text": { f: "IBM Plex Serif", z: 11, line: 1.25, below: .1 }, "Default Paragraph Style": { f: "IBM Plex Serif", z: 11, line: 1.15 }, "Block Quotation": { f: "IBM Plex Serif", z: 11, line: 1.25, above: .04, below: .14, left: .4, right: .4 }, Caption: { f: "IBM Plex Serif", z: 10, i: 1, line: 1.2, above: .04, below: .2 }, "Preformatted Text": { f: "Hack", z: 9.5, line: 1.3, below: .1 },
});
export const LOOKS = ["b", "i", "u", "s", "v", "c", "hl", "z", "f", "k", "l", "x"], KEEP = ["align", "line", "above", "below", "left", "right", "first", "hyph", "keep", "whole"];
const same = (a, b) => LOOKS.every(k => (a[k] ?? null) === (b[k] ?? null));
export const textOf = b => b.fig ? "" : b.r.map(r => r.t).join(""), len = b => b.fig ? 0 : b.r.reduce((n, r) => n + r.t.length, 0);
export const tidy = r => { const out = []; for (const x of r) { if (!x.t) continue; const p = out.at(-1); p && same(p, x) ? p.t += x.t : out.push({ ...x }); } return out; };
export const cut = (b, a, z) => { const out = []; let n = 0; for (const r of b.r) { const s = Math.max(0, a - n), e = Math.min(r.t.length, z - n); if (e > s) out.push({ ...r, t: r.t.slice(s, e) }); n += r.t.length; } return out; };
export const put = (b, a, z, runs) => { b.r = tidy([...cut(b, 0, a), ...runs, ...cut(b, z, len(b))]); };
// how the text before a place looks, which is how text that is typed there will look
export const lookAt = (b, o) => { let n = 0, at = b.r?.[0]; for (const r of b.r ?? []) { if (n >= o && n) break; at = r; n += r.t.length; } const { t, x: _, ...x } = at ?? {}; if (at && n === o) { delete x.k; delete x.l; } return x; };
export const paint = (b, a, z, look) => { b.r = tidy([...cut(b, 0, a), ...cut(b, a, z).map(r => { r = { ...r, ...look }; for (const k in look) if (look[k] == null || look[k] === false) delete r[k]; return r; }), ...cut(b, z, len(b))]); };
// changes that are recorded: a run has x: "+" when it was put there, "-" when it was taken away
export const strike = r => r.filter(x => x.x !== "+").map(x => ({ ...x, x: "-" })), said = b => b.fig ? "" : b.r.map(r => r.x === "-" ? "" : r.t).join("");
let n = 0; export const id = () => "b" + ++n;
export const para = (s, t = "", a = {}) => ({ id: id(), s, a, r: typeof t === "string" ? t ? [{ t }] : [] : t });
export const before = (a, b) => a[0] < b[0] || a[0] === b[0] && a[1] <= b[1];
export const EMPTY = () => ({ page: { size: "A4", margin: "Normal" }, styles: STYLES(), blocks: [para("Body Text")], comments: [] });

const H = (n, t) => para(`Heading ${n}`, t), P = (t, a) => para("Body Text", t, a), L = (list, ...all) => all.map((t, i) => para("Body Text", t, { list, ...i < all.length - 1 && { below: .03 } }));
export const REPORT = () => ({ sel: [[4, 100], [4, 100]],
  page: { size: "A4", margin: "Normal", header: "Northgate Library: Feasibility Report" }, styles: STYLES(),
  comments: [{ id: "c1", who: "Ines Moreau", when: "18:33", text: "Could we say which garden? There are two.", replies: [] }, { id: "c2", who: "Tom Achterberg", when: "17:05", text: "Is this the net area?", replies: [{ who: "Ines Moreau", when: "17:20", text: "Net, measured between the walls." }] }, { id: "c3", who: "Priya Nair", when: "Yesterday", text: "The same figure as in the budget.", replies: [] }],
  blocks: [
    para("Title", "Northgate Library"), para("Subtitle", "Feasibility report"),
    H(1, "Summary"),
    P("The ground floor carries nine visits in ten, and today it is the part of the building that serves them worst. Readers come in through a corridor, wait at a closed counter and find the shelves behind it. This chapter sets out a plan that gives the whole street side back to the public."),
    P([{ t: "From the entrance a visitor sees the help desk, the self-service kiosks, the new books and the " }, { t: "windows", k: "c1" }, { t: " on the garden at once. Twenty-four reading places stand in the north light, away from the café noise." }]),
    P("The council asked for three things: longer opening hours, a room for groups of up to forty people, and a building that costs less to heat. The survey of March reached 1,140 readers, and their answers are used throughout this report."),
    H(1, "Why now"),
    P("Work happens in two parts, so that the library never closes for more than eight weeks. The first part covers the ground floor and the lift; the second the study rooms, the archive and the roof."),
    H(2, "The building today"),
    P("The library opened in 1968 for a town of nineteen thousand people. The town has doubled since then and the building has not changed: one entrance up four steps, a corridor of thirty-one metres, and forty-six seats for the nine hundred people who come on a Saturday."),
    P("The structure is sound. The drawings of 1968 and two trial openings made in October confirm that the wall between the corridor and the old reading room carries no load, so it can come out while the first floor stays in use."),
    P("The roof is another matter. It has leaked over the local collection three times in four winters, and the insulation above the first floor is as old as the building."),
    H(2, "What readers want"),
    P("Readers were asked in March what would bring them here more often. They could give more than one answer, and most did:"),
    ...L("•", "more places to sit, asked for by 71 of every hundred readers;", "longer opening hours, by 58;", "an entrance without steps, by 44;", "a quiet room, by 39, and somewhere to eat, by 35."),
    P("People who never use the library gave the same first answer. More than half of them had come in at least once in the last year, found every seat taken and left again."),
    para("Block Quotation", "I bring my own chair in the exam weeks. Nobody has ever said anything about it, because everybody understands."),
    H(1, "The brief"),
    P("The council approved the brief in May. It asks for a library that a reader understands from the door, that stays open in the evening with two members of staff, and that a school class can use without closing it to everybody else."),
    P("Four rules follow from it, and every drawing in this report was checked against them:"),
    ...L("1.", "The whole street side of the ground floor is public.", "Every public room can be reached without a step.", "The help desk can see both entrances and the children’s library.", "Nothing that makes noise stands next to anything that needs quiet."),
    H(1, "Ground floor"),
    P("The ground floor is where most of the money goes. Taking out one wall joins three rooms that were never meant to be apart, and moves the lending desk from the end of the corridor to the middle of the floor."),
    { id: id(), fig: "plan", w: 1 },
    para("Caption", "The ground floor as proposed. The open public room is shown in green."),
    H(2, "One public room"),
    P([{ t: "The reading room, the lobby and the café become a single open room of " }, { t: "204 m²", k: "c2" }, { t: ". Only three columns remain where the corridor wall stood. The shelves stand across the light, so that a reader at a table looks along them to the street." }]),
    P("The café is part of the room and not a shop in it. Its floor is hard and its ceiling is soft, a glazed screen keeps the machines out of the reading room, and it can be locked on its own when it closes before the library does."),
    H(2, "Children’s library"),
    P("The children’s library moves to the quiet corner, with its own doors and a view of the garden. Its shelves stay below 1.2 metres, so that staff can see the whole room from the help desk."),
    P("A round rug for reading aloud seats twenty. Pushchairs have a place by the wall, which is the thing parents asked for most and the thing the present room has never had."),
    H(2, "Meeting room"),
    P("The room next to the stairs seats ten around a table or forty in rows. Schools can book it in the morning and everybody else after three. It has a door of its own to the stairs, so an evening group can stay after the reading room has closed."),
    H(1, "First floor"),
    P("Upstairs the rooms stay where they are. What changes is who can reach them: the new lift stops at a landing that opens on the study rooms on one side and on the archive on the other."),
    H(2, "Quiet study"),
    P("Two rooms of twelve places each look north over the garden. The desks are fixed and have a lamp, a socket and nothing else. The doors close by themselves, and the carpet of the old reading room is used again on the floor."),
    H(2, "Local archive"),
    P("The archive holds the parish registers, nine thousand photographs and the newspapers of the town since 1871. It moves away from the outer wall, into the only room of the building whose temperature hardly changes over the year."),
    P("Half of the photographs have been scanned. The rest can be done in the eight weeks in which the first floor is closed, by the same people who would otherwise be moving boxes."),
    H(1, "Services"),
    P("The pipes and cables of the building run in the corridor wall that is to come out. They have to be moved anyway, which is the best reason to replace them now rather than in five years."),
    H(2, "Heating and air"),
    P("Two heat pumps on the flat roof replace the boiler of 1994. Together with the new roof and windows they bring the heat that the building needs in a year from 214 to 88 megawatt hours. Fresh air comes in low by the windows and leaves over the stairs, without a fan on most days."),
    H(2, "Light"),
    P("Every reading place gets daylight from the side. The lamps above the shelves are lit only while somebody stands there, and the windows on the street stay lit until eleven, so that the library is easy to find in the evening."),
    H(1, "Cost and programme"),
    P([{ t: "The forecast at the end of November is " }, { t: "€1,639,900", b: 1, k: "c3" }, { t: " without VAT, which is €51,600 below the approved budget. The windows cost more than planned; the roof, the services and the fees cost less. A reserve of €62,000 is still in the forecast and has not been touched." }]),
    P("The work takes fourteen months from the day the council decides. The ground floor closes for eight weeks from 1 March 2027, and a smaller library stays open in the meeting room of the town hall for as long as that lasts."),
    H(1, "Risks"),
    P("Three things could still change the cost or the date:"),
    ...L("1.", "The ground under the lift has not been opened. One day of digging in January will tell.", "The windows are made to measure and take sixteen weeks. They have to be ordered before the end of the year.", "The furniture has not been awarded. Buying it together with the school saves about a tenth."),
    P("None of the three stops the work from starting. The reserve covers the first two together, and the third can only make the project cheaper."),
    H(1, "Sources"),
    ...L("•", "Survey of readers, 2 to 28 March 2026, 1,140 answers.", "Drawings of the building, town archive, 1968, sheets 4 to 19.", "Report on the structure, Studio Kestrel, October 2026.", "Library Budget, status 30 November 2026."),
  ],
});
export const LETTER = () => ({ page: { size: "A4", margin: "Wide" }, styles: STYLES(), comments: [], blocks: [para("Body Text", "Northgate Library\n12 Garden Street", { align: "right", below: .5 }), para("Heading 2", "Eight weeks in the town hall"), P("Dear reader,"), P("From 1 March the ground floor of the library is closed for eight weeks. A smaller library moves into the meeting room of the town hall for that time, with the new books, the newspapers and the children’s corner."), P("Books you have at home can stay there: nothing has to come back before the end of April. What you have reserved waits for you at the town hall."), P("When we open again there will be a door without steps, a café, and a chair for everybody."), P("Kind regards,"), P("The library team", { above: .3 })] });
