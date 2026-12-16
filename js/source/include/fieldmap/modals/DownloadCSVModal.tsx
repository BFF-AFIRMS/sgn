import React, { useState } from 'react';

import { Modal } from '../../@generic';
import { useModals } from '../contexts/ModalsContext';
import { CsvDownloadOpts } from '../types';
import { useDownloadLayoutCSV } from '../hooks/useDownloadLayoutCSV';

export const DownloadCSVModal: React.FC = () => {
    const {
        showDownloadCSVModal: show,
        setShowDownloadCSVModal: setShow
    } = useModals();

    const [csvDownloadOpts, setCsvDownloadOpts] = useState<CsvDownloadOpts>({
        accession: true,
        obsUnit: false,
        seedlot: false,
        plotId: false,
        plotNum: false,
        familyName: false,
        crossName: false,
        borderLabel: 'Border'
    });

    const {
        downloadLayoutCSV
    } = useDownloadLayoutCSV();

    const handleDownload = () => {
        downloadLayoutCSV(csvDownloadOpts);
        setShow(false);
    };

    return (
        <Modal
            show={show}
            onDismiss={() => setShow(false)}
            title="Download Spatial Layout Customizer"
            footer={
                <>
                    <button className="btn btn-default" onClick={() => setShow(false)}>Close</button>
                    <button className="btn btn-primary" onClick={handleDownload}>Download CSV</button>
                </>
            }
        >
            <div className="checkbox">
                <label><input type="checkbox" checked={csvDownloadOpts.accession} onChange={e => setCsvDownloadOpts({ ...csvDownloadOpts, accession: e.target.checked })} /> Accession Name</label>
            </div>
            <div className="checkbox">
                <label><input type="checkbox" checked={csvDownloadOpts.obsUnit} onChange={e => setCsvDownloadOpts({ ...csvDownloadOpts, obsUnit: e.target.checked })} /> Plot Name</label>
            </div>
            <div className="checkbox">
                <label><input type="checkbox" checked={csvDownloadOpts.seedlot} onChange={e => setCsvDownloadOpts({ ...csvDownloadOpts, seedlot: e.target.checked })} /> Seedlot Name</label>
            </div>
            <div className="checkbox">
                <label><input type="checkbox" checked={csvDownloadOpts.plotId} onChange={e => setCsvDownloadOpts({ ...csvDownloadOpts, plotId: e.target.checked })} /> Plot ID</label>
            </div>
            <div className="checkbox">
                <label><input type="checkbox" checked={csvDownloadOpts.plotNum} onChange={e => setCsvDownloadOpts({ ...csvDownloadOpts, plotNum: e.target.checked })} /> Plot Number</label>
            </div>
            <div className="checkbox">
                <label><input type="checkbox" checked={csvDownloadOpts.familyName} onChange={e => setCsvDownloadOpts({ ...csvDownloadOpts, familyName: e.target.checked })} /> Family</label>
            </div>
            <div className="checkbox">
                <label><input type="checkbox" checked={csvDownloadOpts.crossName} onChange={e => setCsvDownloadOpts({ ...csvDownloadOpts, crossName: e.target.checked })} /> Cross</label>
            </div>
            <div className="form-group tw:min-w-45">
                <label>Border Label:</label>
                <select
                    className="form-control"
                    defaultValue={csvDownloadOpts.borderLabel}
                    onChange={e => setCsvDownloadOpts({ ...csvDownloadOpts, borderLabel: e.target.value })}
                >
                    <option value="Border">Border</option>
                    <option value="empty">Empty Cell</option>
                </select>
            </div>
        </Modal>
    );
};
