import React, { useEffect, useState } from 'react';

import { Modal } from '../../@generic';
import { useModals } from '../contexts/ModalsContext';
import { useLayoutConfig } from '../contexts/LayoutConfigContext';

export const SecondaryAxisModal: React.FC = () => {
    const {
        showSecondaryAxisModal: show,
        setShowSecondaryAxisModal: setShow,
    } = useModals();

    const {
        secondaryAxis, setSecondaryAxis,
    } = useLayoutConfig();

    const [secondaryXAxisLabel, setSecondaryXAxisLabel] = useState('');
    const [secondaryYAxisLabel, setSecondaryYAxisLabel] = useState('');
    const [secondaryXAxisValues, setSecondaryXAxisValues] = useState('');
    const [secondaryYAxisValues, setSecondaryYAxisValues] = useState('');

    useEffect(() => {
        if (show) {
            setSecondaryXAxisLabel(secondaryAxis?.xLabel || '');
            setSecondaryYAxisLabel(secondaryAxis?.yLabel || '');
            setSecondaryXAxisValues(secondaryAxis?.xValues?.join(',') || '');
            setSecondaryYAxisValues(secondaryAxis?.yValues?.join(',') || '');
        }
    }, [show, secondaryAxis]);

    const handleApply = async () => {
        setSecondaryAxis({
            xLabel: secondaryXAxisLabel,
            yLabel: secondaryYAxisLabel,
            xValues: secondaryXAxisValues,
            yValues: secondaryYAxisValues,
        });
        setShow(false);
    };

    return (
        <Modal
            show={show}
            onDismiss={() => setShow(false)}
            title="Change Secondary Axis"
            footer={
                <>
                    <button className="btn btn-default" onClick={() => setShow(false)}>Cancel</button>
                    <button className="btn btn-primary" onClick={handleApply}>Apply</button>
                </>
            }
        >
            <div className="form-group">
                <label>Secondary X Axis Label:</label>
                <input type="text" className="form-control" value={secondaryXAxisLabel} onChange={e => setSecondaryXAxisLabel(e.target.value)} />
            </div>
            <div className="form-group">
                <label>Secondary X Axis Values (comma-separated):</label>
                <input type="text" className="form-control" value={secondaryXAxisValues} onChange={e => setSecondaryXAxisValues(e.target.value)} />
            </div>
            <div className="form-group">
                <label>Secondary Y Axis Label:</label>
                <input type="text" className="form-control" value={secondaryYAxisLabel} onChange={e => setSecondaryYAxisLabel(e.target.value)} />
            </div>
            <div className="form-group">
                <label>Secondary Y Axis Values (comma-separated):</label>
                <input type="text" className="form-control" value={secondaryYAxisValues} onChange={e => setSecondaryYAxisValues(e.target.value)} />
            </div>
        </Modal>
    );
};
