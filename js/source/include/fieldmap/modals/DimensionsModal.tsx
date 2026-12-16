import React, { useEffect, useState } from 'react';

import { Modal } from '../../@generic';
import { AccessionAutocomplete } from '../../autocomplete';
import { useModals } from '../contexts/ModalsContext';
import { usePlotGrid } from '../contexts/PlotGridContext';

export const DimensionsModal: React.FC = () => {
    const {
        showDimDialog: show,
        setShowDimDialog: setShow,
    } = useModals();

    const {
        applyDimensions,
        bounds
    } = usePlotGrid();

    const [dimRowsInput, setDimRowsInput] = useState('');
    const [dimColsInput, setDimColsInput] = useState('');
    const [fillerAccessionInput, setFillerAccessionInput] = useState('');
    const [preserveGaps, setPreserveGaps] = useState(true);

    useEffect(() => {
        setDimRowsInput((bounds.numRows || '').toString());
        setDimColsInput((bounds.numCols || '').toString());
    }, [bounds, show]);

    const handleApplyDimensions = async () => {
        await applyDimensions(dimRowsInput, dimColsInput, preserveGaps, fillerAccessionInput);
        setShow(false);
    };

    return (
        <Modal
            show={show}
            onDismiss={() => setShow(false)}
            title="Change Layout Dimensions"
            footer={
                <>
                    <button className="btn btn-default" onClick={() => setShow(false)}>Cancel</button>
                    <button className="btn btn-primary" onClick={handleApplyDimensions}>Apply</button>
                </>
            }
        >
            <div className="form-group">
                <label>Rows:</label>
                <input type="number" className="form-control" value={dimRowsInput} onChange={e => setDimRowsInput(e.target.value)} />
            </div>
            <div className="form-group">
                <label>Columns:</label>
                <input type="number" className="form-control" value={dimColsInput} onChange={e => setDimColsInput(e.target.value)} />
            </div>
            <div className="form-group">
                <label>Filler Accession (Optional):</label>
                <AccessionAutocomplete value={fillerAccessionInput} onChange={setFillerAccessionInput} className="form-control" />
            </div>
            <div className="form-check tw:flex tw:items-center">
                <label className="form-check-label">
                    <input type="checkbox" className="form-check-input tw:mr-2!" checked={preserveGaps} onChange={e => setPreserveGaps(e.target.checked)} />
                    Preserve gaps between plots
                </label>
            </div>
        </Modal>
    );
};
