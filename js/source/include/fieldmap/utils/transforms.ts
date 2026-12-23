import { GridBounds } from '../types';

export const CELL_SIZE = 52;

export interface AffineMatrix {
	a: number;
	b: number;
	c: number;
	d: number;
	e: number;
	f: number;
}

export interface Point {
	x: number;
	y: number;
}

export const applyToPoint = (matrix: AffineMatrix, point: Point): Point => {
	return {
		x: matrix.a * point.x + matrix.c * point.y + matrix.e,
		y: matrix.b * point.x + matrix.d * point.y + matrix.f,
	};
};

export const cellToSvgMatrix = (renderBounds: GridBounds, invertCols: boolean, invertRows: boolean): AffineMatrix => ({
	a: invertCols ? -CELL_SIZE : CELL_SIZE,
	b: 0,
	c: 0,
	d: invertRows ? CELL_SIZE : -CELL_SIZE,
	e: invertCols ? CELL_SIZE * (renderBounds.numCols + renderBounds.minCol - 1) : -CELL_SIZE * renderBounds.minCol,
	f: invertRows ? -CELL_SIZE * renderBounds.minRow : CELL_SIZE * (renderBounds.numRows + renderBounds.minRow - 1),
});

export const rotatePlotMatrix = (bounds: GridBounds): AffineMatrix => ({
	a: 0,
	b: -1,
	c: 1,
	d: 0,
	e: 0,
	f: bounds.maxCol + bounds.minCol,
});

export const transposePlotMatrix = (): AffineMatrix => ({
	a: 0,
	b: 1,
	c: 1,
	d: 0,
	e: 0,
	f: 0,
});

export const translate = (dx: number, dy: number): AffineMatrix => ({
	a: 1,
	b: 0,
	c: 0,
	d: 1,
	e: dx,
	f: dy,
});

/**
 * Matrix composition: applies `second`, then `first` (i.e. `first` after `second`).
 */
export const compose = (m1: AffineMatrix, m2: AffineMatrix): AffineMatrix => ({
	a: m1.a * m2.a + m1.c * m2.b,
	b: m1.b * m2.a + m1.d * m2.b,
	c: m1.a * m2.c + m1.c * m2.d,
	d: m1.b * m2.c + m1.d * m2.d,
	e: m1.a * m2.e + m1.c * m2.f + m1.e,
	f: m1.b * m2.e + m1.d * m2.f + m1.f,
});

export const invert = (matrix: AffineMatrix): AffineMatrix => {
	const det = matrix.a * matrix.d - matrix.b * matrix.c;
	if (det === 0) {
		throw new Error('Matrix is not invertible');
	}
	return {
		a: matrix.d / det,
		b: -matrix.b / det,
		c: -matrix.c / det,
		d: matrix.a / det,
		e: (matrix.c * matrix.f - matrix.d * matrix.e) / det,
		f: (matrix.b * matrix.e - matrix.a * matrix.f) / det,
	}
};

export const applyToDirection = (matrix: AffineMatrix, point: Point): Point => {
	return {
		x: matrix.a * point.x + matrix.c * point.y,
		y: matrix.b * point.x + matrix.d * point.y,
	};
};

export const gridToSvgMatrix = (renderBounds: GridBounds, invertCols: boolean, invertRows: boolean): AffineMatrix => ({
	a: invertCols ? -CELL_SIZE : CELL_SIZE,
	b: 0,
	c: 0,
	d: invertRows ? CELL_SIZE : -CELL_SIZE,
	e: invertCols ? CELL_SIZE * (renderBounds.numCols + renderBounds.minCol) : -CELL_SIZE * renderBounds.minCol,
	f: invertRows ? -CELL_SIZE * renderBounds.minRow : CELL_SIZE * (renderBounds.numRows + renderBounds.minRow),
})

/**
 * Rotate map for overlay geometry.
 *
 * rotatePlotMatrix moves a plot's anchor corner; its continuous extension -- the
 * map that sends a cell square onto the square of the rotated plot -- is that
 * rotation followed by a translation of one cell in y. compose applies its
 * second argument first, so the translation is the outer one.
 */
export const rotateOverlayMatrix = (bounds: GridBounds): AffineMatrix =>
	compose(translate(0, 1), rotatePlotMatrix(bounds));
