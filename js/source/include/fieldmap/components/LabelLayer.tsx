import React, { useMemo } from 'react';
import { usePlotGrid } from '../contexts/PlotGridContext';
import { useLayoutConfig } from '../contexts/LayoutConfigContext';
import { findLevelCode, plotNumberOf } from '../utils/levels';
import { CELL_SIZE, applyToPoint, cellToSvgMatrix } from '../utils/transforms';

interface LabelLayerProps { }

export const LabelLayer: React.FC<LabelLayerProps> = ({ }) => {
    const {
        bounds,
        renderBounds,
        gridMatrix,
        overlappingPlots,
        transformedSecondaryAxis,
        axisOrientation,
    } = usePlotGrid();

    const {
        invertRows,
        invertCols,
        labelVar,
        labelSize,
    } = useLayoutConfig();

    const toSvg = useMemo(
        () => cellToSvgMatrix(renderBounds, invertCols, invertRows),
        [renderBounds, invertCols, invertRows]
    );

    const gridWidth = renderBounds.numCols * CELL_SIZE;
    const gridHeight = renderBounds.numRows * CELL_SIZE;

    return (
        <g style={{ pointerEvents: 'none' }}>
            {/* Column Axis Values (Top and Bottom) */}
            {Array.from({ length: bounds.numCols }, (_, i) => bounds.minCol + i).map(col => {
                const label = axisOrientation.x.reversed ? bounds.minCol + bounds.maxCol - col : col;
                const displayX = applyToPoint(toSvg, { x: col, y: bounds.minRow }).x + 25;

                return (
                    <React.Fragment key={`col-lbl-grp-${col}`}>
                        <text x={displayX} y={-10} textAnchor="middle" fontSize="11" fontWeight="bold" fill="#000">
                            {label}
                        </text>
                        <text x={displayX} y={renderBounds.numRows * CELL_SIZE + 20} textAnchor="middle" fontSize="11" fontWeight="bold" fill="#000">
                            {label}
                        </text>
                    </React.Fragment>
                );
            })}

            {/* Secondary Column Axis Values (Top and Bottom) */}
            {transformedSecondaryAxis?.xValues?.length && Array.from({ length: bounds.numCols }, (_, i) => bounds.minCol + i).map(column => {
                const axisValue = transformedSecondaryAxis.xValues?.[column - bounds.minCol];
                if (axisValue === undefined) {
                    return null;
                }

                const displayX = applyToPoint(toSvg, { x: column, y: bounds.minRow }).x + 25;

                return (
                    <React.Fragment key={`sec-col-lbl-grp-${column}`}>
                        <text x={displayX} y={-26} textAnchor="middle" fontSize="11" fontWeight="bold" fill="#000">
                            {axisValue}
                        </text>
                        <text x={displayX} y={gridHeight + 36} textAnchor="middle" fontSize="11" fontWeight="bold" fill="#000">
                            {axisValue}
                        </text>
                    </React.Fragment>
                );
            })}

            {/* Secondary Column Axis Label */}
            {transformedSecondaryAxis?.xLabel && (
                <>
                    <text
                        x={(renderBounds.numCols * CELL_SIZE) / 2}
                        y={-42}
                        textAnchor="middle"
                        fontSize="12"
                        fontWeight="bold"
                        fill="#000"
                    >
                        {transformedSecondaryAxis.xLabel}
                    </text>
                    <text
                        x={(renderBounds.numCols * CELL_SIZE) / 2}
                        y={renderBounds.numRows * CELL_SIZE + CELL_SIZE}
                        textAnchor="middle"
                        fontSize="12"
                        fontWeight="bold"
                        fill="#000"
                    >
                        {transformedSecondaryAxis.xLabel}
                    </text>
                </>
            )}

            {/* Row Axis Values (Left and Right) */}
            {Array.from({ length: bounds.numRows }, (_, i) => bounds.minRow + i).map((row) => {
                const label = axisOrientation.y.reversed ? bounds.minRow + bounds.maxRow - row : row;
                const displayY = applyToPoint(toSvg, { x: bounds.minCol, y: row }).y + 30;

                return (
                    <React.Fragment key={`row-lbl-grp-${row}`}>
                        <text x={-20} y={displayY} textAnchor="middle" fontSize="11" fontWeight="bold" fill="#000">
                            {label}
                        </text>
                        <text x={renderBounds.numCols * CELL_SIZE + 20} y={displayY} textAnchor="middle" fontSize="11" fontWeight="bold" fill="#000">
                            {label}
                        </text>
                    </React.Fragment>
                );
            })}

            {/* Secondary Row Axis Values (Left and Right) */}
            {transformedSecondaryAxis?.yValues?.length && Array.from({ length: bounds.numRows }, (_, i) => bounds.minRow + i).map(row => {
                const axisValue = transformedSecondaryAxis.yValues?.[row - bounds.minRow];
                if (axisValue === undefined) {
                    return null;
                }

                const displayY = applyToPoint(toSvg, { x: bounds.minCol, y: row }).y + 30;

                return (
                    <React.Fragment key={`sec-row-lbl-grp-${row}`}>
                        <text x={-40} y={displayY} textAnchor="middle" fontSize="11" fontWeight="bold" fill="#000">
                            {axisValue}
                        </text>
                        <text x={gridWidth + 40} y={displayY} textAnchor="middle" fontSize="11" fontWeight="bold" fill="#000">
                            {axisValue}
                        </text>
                    </React.Fragment>
                );
            })}

            {/* Secondary Row Axis Label */}
            {transformedSecondaryAxis?.yLabel && (
                <>
                    <text
                        x={-60}
                        y={gridHeight / 2}
                        transform={`rotate(-90, -60, ${gridHeight / 2})`}
                        textAnchor="middle"
                        fontSize="12"
                        fontWeight="bold"
                        fill="#000"
                    >
                        {transformedSecondaryAxis.yLabel}
                    </text>
                    <text
                        x={gridWidth + 60}
                        y={gridHeight / 2}
                        transform={`rotate(90, ${gridWidth + 60}, ${gridHeight / 2})`}
                        textAnchor="middle"
                        fontSize="12"
                        fontWeight="bold"
                        fill="#000"
                    >
                        {transformedSecondaryAxis.yLabel}
                    </text>
                </>
            )}

            {/* Individual Plot Labels */}
            {gridMatrix.map(row => row.map(plot => {
                if (plot.type !== 'data' || plot.additionalInfo?.isObsolete) {
                    return null;
                }

                const coordKey = `${plot.observationUnitPosition?.positionCoordinateX}-${plot.observationUnitPosition?.positionCoordinateY}`;
                const isOverlapping = !!overlappingPlots[coordKey];
                if (isOverlapping) {
                    return null;
                }

                let labelText = plotNumberOf(plot.observationUnitPosition) || '';
                if (labelVar === 'germplasm') {
                    labelText = plot.germplasmName || plot.crossName || plot.additionalInfo?.familyName || '';
                    if (labelText === 'Filler') labelText = '';
                } else if (labelVar === 'block') {
                    labelText = findLevelCode(plot.observationUnitPosition?.observationLevelRelationships, 'block') || '';
                } else if (labelVar === 'family_name') {
                    labelText = plot.additionalInfo?.familyName || '';
                } else if (labelVar === 'cross_name') {
                    labelText = plot.crossName || '';
                }

                if (!labelText) {
                    return null;
                }

                const column = Number(plot.observationUnitPosition.positionCoordinateX);
                const plotRow = Number(plot.observationUnitPosition.positionCoordinateY);
                const { x: plotX, y: plotY } = applyToPoint(toSvg, { x: column, y: plotRow });

                return (
                    <text
                        key={`plot-lbl-${plot.observationUnitDbId}`}
                        x={plotX + 25}
                        y={plotY + (labelVar === 'germplasm' ? (column % 2 ? 20 : 40) : 30)}
                        textAnchor="middle"
                        fill="#000"
                        fontSize={labelSize}
                        fontWeight="bold"
                    >
                        {labelText}
                    </text>
                );
            }))}
        </g>
    );
};
