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