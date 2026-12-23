import test from 'tape';
import { GridBounds } from '../../source/include/fieldmap/types';
import {
    AffineMatrix,
    CELL_SIZE,
    applyToPoint,
    cellToSvgMatrix,
    rotatePlotMatrix,
    transposePlotMatrix,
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
