import test from 'tape';
import { GridBounds } from '../../source/include/fieldmap/types';
import {
    AffineMatrix,
    CELL_SIZE,
    applyToDirection,
    applyToPoint,
    cellToSvgMatrix,
    compose,
    gridToSvgMatrix,
    invert,
    rotateOverlayMatrix,
    rotatePlotMatrix,
    transposePlotMatrix,
    translate,
} from '../../source/include/fieldmap/utils/transforms';

const makeBounds = (minCol: number, maxCol: number, minRow: number, maxRow: number): GridBounds => ({
    minCol,
    maxCol,
    minRow,
    maxRow,
    numCols: maxCol - minCol + 1,
    numRows: maxRow - minRow + 1,
});

// The scalar arithmetic PlotLayer and LabelLayer use to place a plot cell; the
// cell -> SVG matrix has to reproduce it exactly.
const legacyPlotPosition = (
    renderBounds: GridBounds,
    col: number,
    row: number,
    invertCols: boolean,
    invertRows: boolean
) => {
    const cIdx = col - renderBounds.minCol;
    const rIdx = row - renderBounds.minRow;
    const displayXIdx = invertCols ? renderBounds.numCols - cIdx - 1 : cIdx;
    const displayY = invertRows ? rIdx : renderBounds.numRows - rIdx - 1;
    return { x: displayXIdx * 52, y: displayY * 52 };
};

const invertCombinations: [boolean, boolean][] = [
    [false, false],
    [true, false],
    [false, true],
    [true, true],
];

test('Fieldmap Transforms - CELL_SIZE is the cell pitch the renderer uses', (t) => {
    t.equal(CELL_SIZE, 52, 'A plot cell is 52 SVG units wide');
    t.end();
});

test('Fieldmap Transforms - applyToPoint applies an affine matrix to a point', (t) => {
    const matrix: AffineMatrix = { a: 2, b: 3, c: 5, d: 7, e: 11, f: 13 };

    t.deepEqual(
        applyToPoint(matrix, { x: 17, y: 19 }),
        { x: 2 * 17 + 5 * 19 + 11, y: 3 * 17 + 7 * 19 + 13 },
        'x uses a, c and e; y uses b, d and f'
    );

    t.end();
});

test('Fieldmap Transforms - cellToSvgMatrix places the corner cells', (t) => {
    const bounds = makeBounds(1, 4, 1, 3);

    const plain = cellToSvgMatrix(bounds, false, false);
    t.deepEqual(applyToPoint(plain, { x: 1, y: 3 }), { x: 0, y: 0 }, 'Non-inverted: (minCol, maxRow) is the top-left cell');
    t.deepEqual(applyToPoint(plain, { x: 4, y: 1 }), { x: 3 * 52, y: 2 * 52 }, 'Non-inverted: (maxCol, minRow) is the bottom-right cell');

    const inverted = cellToSvgMatrix(bounds, true, true);
    t.deepEqual(applyToPoint(inverted, { x: 1, y: 1 }), { x: 3 * 52, y: 0 }, 'Inverted: (minCol, minRow) is the top-right cell');
    t.deepEqual(applyToPoint(inverted, { x: 4, y: 3 }), { x: 0, y: 2 * 52 }, 'Inverted: (maxCol, maxRow) is the bottom-left cell');

    t.end();
});

test('Fieldmap Transforms - cellToSvgMatrix reproduces the legacy plot position arithmetic', (t) => {
    const bounds = makeBounds(1, 4, 1, 3);
    const renderBoundsVariants: [string, GridBounds][] = [
        ['without a border ring', bounds],
        ['with a border ring', makeBounds(0, 5, 0, 4)],
    ];

    for (const [label, renderBounds] of renderBoundsVariants) {
        for (const [invertCols, invertRows] of invertCombinations) {
            const matrix = cellToSvgMatrix(renderBounds, invertCols, invertRows);

            for (let col = bounds.minCol; col <= bounds.maxCol; col++) {
                for (let row = bounds.minRow; row <= bounds.maxRow; row++) {
                    t.deepEqual(
                        applyToPoint(matrix, { x: col, y: row }),
                        legacyPlotPosition(renderBounds, col, row, invertCols, invertRows),
                        `${label}, invertCols=${invertCols}, invertRows=${invertRows}: cell (${col},${row})`
                    );
                }
            }
        }
    }

    t.end();
});

test('Fieldmap Transforms - rotatePlotMatrix matches the rotateLayout coordinate map', (t) => {
    const bounds = makeBounds(1, 4, 1, 3);
    const matrix = rotatePlotMatrix(bounds);

    for (let col = bounds.minCol; col <= bounds.maxCol; col++) {
        for (let row = bounds.minRow; row <= bounds.maxRow; row++) {
            t.deepEqual(
                applyToPoint(matrix, { x: col, y: row }),
                { x: row, y: bounds.maxCol - col + bounds.minCol },
                `Rotates cell (${col},${row})`
            );
        }
    }

    t.end();
});

test('Fieldmap Transforms - transposePlotMatrix swaps the two coordinates', (t) => {
    const matrix = transposePlotMatrix();

    for (const [col, row] of [[1, 1], [2, 5], [7, 3], [0, 0]]) {
        t.deepEqual(
            applyToPoint(matrix, { x: col, y: row }),
            { x: row, y: col },
            `Transposes cell (${col},${row})`
        );
    }

    t.end();
});

test('Fieldmap Transforms - four rotations and two transposes are identities', (t) => {
    const startBounds = makeBounds(1, 4, 1, 3);
    const start = { x: 2, y: 1 };

    let bounds = startBounds;
    let rotated = start;
    for (let i = 0; i < 4; i++) {
        rotated = applyToPoint(rotatePlotMatrix(bounds), rotated);
        bounds = {
            minCol: bounds.minRow,
            maxCol: bounds.maxRow,
            minRow: bounds.minCol,
            maxRow: bounds.maxCol,
            numCols: bounds.numRows,
            numRows: bounds.numCols,
        };
    }

    t.deepEqual(rotated, start, 'Four rotations return the coordinate to where it started');
    t.deepEqual(bounds, startBounds, 'Four rotations restore the bounds');

    let transposed = start;
    transposed = applyToPoint(transposePlotMatrix(), transposed);
    transposed = applyToPoint(transposePlotMatrix(), transposed);
    t.deepEqual(transposed, start, 'Two transposes return the coordinate to where it started');

    t.end();
});

test('Fieldmap Transforms - translate shifts points but not directions', (t) => {
    const move = translate(7, -3);

    t.deepEqual(applyToPoint(move, { x: 2, y: 5 }), { x: 9, y: 2 }, 'Shifts a point by the offset');
    t.deepEqual(applyToDirection(move, { x: 2, y: 5 }), { x: 2, y: 5 }, 'A direction is left alone');

    t.end();
});

test('Fieldmap Transforms - applyToDirection applies only the linear part', (t) => {
    const matrix: AffineMatrix = { a: 2, b: 3, c: 5, d: 7, e: 11, f: 13 };

    t.deepEqual(
        applyToDirection(matrix, { x: 17, y: 19 }),
        { x: 2 * 17 + 5 * 19, y: 3 * 17 + 7 * 19 },
        'x uses a and c; y uses b and d; e and f are ignored'
    );

    t.end();
});

test('Fieldmap Transforms - compose applies its second argument first', (t) => {
    const bounds = makeBounds(1, 4, 1, 3);
    const rotate = rotatePlotMatrix(bounds);
    const move = translate(0, 1);
    const point = { x: 2, y: 1 };

    t.deepEqual(
        applyToPoint(compose(rotate, move), point),
        applyToPoint(rotate, applyToPoint(move, point)),
        'compose(m1, m2) is m1 after m2'
    );

    t.notDeepEqual(
        applyToPoint(compose(move, rotate), point),
        applyToPoint(compose(rotate, move), point),
        'The order of the arguments matters'
    );

    t.end();
});

test('Fieldmap Transforms - invert undoes a matrix', (t) => {
    const bounds = makeBounds(1, 4, 1, 3);
    const renderBounds = makeBounds(0, 5, 0, 4);
    const matrices: [string, AffineMatrix][] = [
        ['cellToSvgMatrix', cellToSvgMatrix(renderBounds, true, false)],
        ['gridToSvgMatrix', gridToSvgMatrix(renderBounds, false, true)],
        ['rotatePlotMatrix', rotatePlotMatrix(bounds)],
        ['rotateOverlayMatrix', rotateOverlayMatrix(bounds)],
        ['translate', translate(3, -4)],
    ];
    const point = { x: 2.5, y: 1.25 };

    for (const [label, matrix] of matrices) {
        const roundTripped = applyToPoint(invert(matrix), applyToPoint(matrix, point));
        t.ok(
            Math.abs(roundTripped.x - point.x) < 1e-9 && Math.abs(roundTripped.y - point.y) < 1e-9,
            `${label}: the inverse takes the point back`
        );
    }

    t.throws(
        () => invert({ a: 0, b: 0, c: 0, d: 0, e: 1, f: 1 }),
        'A singular matrix is rejected'
    );

    t.end();
});

test('Fieldmap Transforms - gridToSvgMatrix maps grid boundaries', (t) => {
    const bounds = makeBounds(1, 4, 1, 3);

    const plain = gridToSvgMatrix(bounds, false, false);
    t.deepEqual(applyToPoint(plain, { x: 1, y: 1 }), { x: 0, y: 3 * 52 }, 'Non-inverted: (minCol, minRow) is the bottom-left corner');
    t.deepEqual(applyToPoint(plain, { x: 5, y: 4 }), { x: 4 * 52, y: 0 }, 'Non-inverted: (maxCol + 1, maxRow + 1) is the top-right corner');

    const inverted = gridToSvgMatrix(bounds, true, true);
    t.deepEqual(applyToPoint(inverted, { x: 1, y: 1 }), { x: 4 * 52, y: 0 }, 'Inverted: (minCol, minRow) is the top-right corner');
    t.deepEqual(applyToPoint(inverted, { x: 5, y: 4 }), { x: 0, y: 3 * 52 }, 'Inverted: (maxCol + 1, maxRow + 1) is the bottom-left corner');

    const borderRing = makeBounds(0, 5, 0, 4);
    t.deepEqual(
        applyToPoint(gridToSvgMatrix(borderRing, false, false), { x: 1, y: 1 }),
        { x: 52, y: 4 * 52 },
        'A border ring shifts the data area by one cell'
    );

    t.end();
});

test('Fieldmap Transforms - gridToSvgMatrix cell centres match cellToSvgMatrix cells', (t) => {
    const bounds = makeBounds(1, 4, 1, 3);
    const renderBoundsVariants: [string, GridBounds][] = [
        ['without a border ring', bounds],
        ['with a border ring', makeBounds(0, 5, 0, 4)],
    ];
    const half = CELL_SIZE / 2;

    for (const [label, renderBounds] of renderBoundsVariants) {
        for (const [invertCols, invertRows] of invertCombinations) {
            const cellToSvg = cellToSvgMatrix(renderBounds, invertCols, invertRows);
            const gridToSvg = gridToSvgMatrix(renderBounds, invertCols, invertRows);

            for (let col = bounds.minCol; col <= bounds.maxCol; col++) {
                for (let row = bounds.minRow; row <= bounds.maxRow; row++) {
                    const cellCorner = applyToPoint(cellToSvg, { x: col, y: row });
                    t.deepEqual(
                        applyToPoint(gridToSvg, { x: col + 0.5, y: row + 0.5 }),
                        { x: cellCorner.x + half, y: cellCorner.y + half },
                        `${label}, invertCols=${invertCols}, invertRows=${invertRows}: centre of cell (${col},${row})`
                    );
                }
            }
        }
    }

    t.end();
});

test('Fieldmap Transforms - rotateOverlayMatrix is the plot rotation translated one cell in y', (t) => {
    const bounds = makeBounds(1, 4, 1, 3);

    t.deepEqual(
        rotateOverlayMatrix(bounds),
        { a: 0, b: -1, c: 1, d: 0, e: 0, f: bounds.maxCol + bounds.minCol + 1 },
        'Same rotation as the plots, with the +1 translation'
    );

    t.deepEqual(
        rotateOverlayMatrix(bounds),
        compose(translate(0, 1), rotatePlotMatrix(bounds)),
        'Equal to rotating the plots, then translating one cell in y'
    );

    t.end();
});

test('Fieldmap Transforms - rotateOverlayMatrix maps a cell square onto the rotated plot cell', (t) => {
    const bounds = makeBounds(1, 4, 1, 3);
    const matrix = rotateOverlayMatrix(bounds);

    const squareCorners = (col: number, row: number) => [
        { x: col, y: row },
        { x: col + 1, y: row },
        { x: col, y: row + 1 },
        { x: col + 1, y: row + 1 },
    ].sort((p, q) => p.x - q.x || p.y - q.y);

    for (let col = bounds.minCol; col <= bounds.maxCol; col++) {
        for (let row = bounds.minRow; row <= bounds.maxRow; row++) {
            const actual = squareCorners(col, row)
                .map(p => applyToPoint(matrix, p))
                .sort((p, q) => p.x - q.x || p.y - q.y);

            // The rotated plot sits at (row, maxCol - col + minCol)
            const expected = squareCorners(row, bounds.maxCol - col + bounds.minCol);

            t.deepEqual(actual, expected, `Cell (${col},${row}) maps onto the cell of its rotated plot`);
        }
    }

    t.end();
});

test('Fieldmap Transforms - transposePlotMatrix maps a cell square onto the transposed plot cell', (t) => {
    const bounds = makeBounds(1, 4, 1, 3);
    const matrix = transposePlotMatrix();

    for (let col = bounds.minCol; col <= bounds.maxCol; col++) {
        for (let row = bounds.minRow; row <= bounds.maxRow; row++) {
            const corners = [
                { x: col, y: row },
                { x: col + 1, y: row },
                { x: col, y: row + 1 },
                { x: col + 1, y: row + 1 },
            ].map(p => applyToPoint(matrix, p));

            const expected = [
                { x: row, y: col },
                { x: row + 1, y: col },
                { x: row, y: col + 1 },
                { x: row + 1, y: col + 1 },
            ];

            t.deepEqual(
                corners.sort((p, q) => p.x - q.x || p.y - q.y),
                expected.sort((p, q) => p.x - q.x || p.y - q.y),
                `Cell (${col},${row}) maps onto the cell of its transposed plot`
            );
        }
    }

    t.end();
});

test('Fieldmap Transforms - rotateOverlayMatrix keeps centres and edge midpoints where they belong', (t) => {
    const bounds = makeBounds(1, 4, 1, 3);
    const matrix = rotateOverlayMatrix(bounds);

    // Cell (2,1) rotates into cell (1,3): centre to centre
    t.deepEqual(
        applyToPoint(matrix, { x: 2.5, y: 1.5 }),
        { x: 1.5, y: 3.5 },
        'A cell centre maps to the centre of the rotated cell'
    );

    // The edge shared by (2,1) and (3,1) is the edge shared by (1,3) and (1,2)
    t.deepEqual(
        applyToPoint(matrix, { x: 3, y: 1.5 }),
        { x: 1.5, y: 3 },
        'An edge midpoint maps to the midpoint of the shared edge'
    );

    t.end();
});

test('Fieldmap Transforms - four overlay rotations return a between-cell point home', (t) => {
    const startBounds = makeBounds(1, 4, 1, 3);
    const start = { x: 2.5, y: 1.25 };

    let bounds = startBounds;
    let rotated = start;
    for (let i = 0; i < 4; i++) {
        rotated = applyToPoint(rotateOverlayMatrix(bounds), rotated);
        bounds = {
            minCol: bounds.minRow,
            maxCol: bounds.maxRow,
            minRow: bounds.minCol,
            maxRow: bounds.maxCol,
            numCols: bounds.numRows,
            numRows: bounds.numCols,
        };
    }

    t.deepEqual(rotated, start, 'Four rotations restore the point');
    t.deepEqual(bounds, startBounds, 'Four rotations restore the bounds');

    t.end();
});
