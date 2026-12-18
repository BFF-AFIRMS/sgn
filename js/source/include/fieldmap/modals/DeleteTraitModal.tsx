import React, { useCallback } from 'react';

import { Modal } from '../../@generic';
import { useModals } from '../contexts/ModalsContext';
import { useDeleteTrait } from '../hooks/useDeleteTrait';

export const DeleteTraitModal: React.FC = () => {
    const {
        showDeleteTraitModal: show,
        setShowDeleteTraitModal: setShow
    } = useModals();

    const {
       deleteTrait 
    } = useDeleteTrait();

    const handleDeleteSingleTrait = useCallback(async () => {
        const ok = await deleteTrait();
        if (ok) {
            setShow(false);
        }
    }, [deleteTrait, setShow]);

    return (
        <Modal
            show={show}
            onDismiss={() => setShow(false)}
            title="Assayed Trait Deletion"
            headerClassName="text-center"
            footer={
                <>
                    <button className="btn btn-default" onClick={() => setShow(false)}>Close</button>
                    <button className="btn btn-danger" onClick={handleDeleteSingleTrait}>Delete Trait</button>
                </>
            }
        >
            <p className="font-bold">Are you sure you want to delete this assayed trait?</p>
            <p>All phenotyping data values linked with this trait in this trial will be removed permanently.</p>
        </Modal>
    );
};
