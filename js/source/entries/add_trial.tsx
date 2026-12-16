import React, { useState, useMemo } from 'react';
import { createRoot } from 'react-dom/client';
import { ServerProps } from '../include/add_trial/types';
import { WorkflowPaged, WorkflowPagedStepController } from '../include/workflow_paged';
import { TrialFormProvider, useTrialForm } from '../include/add_trial/contexts/TrialFormContext';
import { BreedbaseListsProvider } from '../include/add_trial/contexts/BreedbaseListsContext';
import { DesignResultProvider, useDesignResult } from '../include/add_trial/contexts/DesignResultContext';
import { IntroStep } from '../include/add_trial/components/steps/IntroStep';
import { DesignDetailsStep } from '../include/add_trial/components/steps/DesignDetailsStep';
import { ReviewDesignStep } from '../include/add_trial/components/steps/ReviewDesignStep';
import { CompleteStep } from '../include/add_trial/components/steps/CompleteStep';
import { PartialRepHelpModal } from '../include/add_trial/modals/PartialRepHelpModal';
import { WorkingModal } from '../include/working_modal';

export const AddTrialApp: React.FC = () => {
    const [showPrepHelp, setShowPrepHelp] = useState(false);
    const { maxStep, setMaxStep, updateField } = useTrialForm();
    const { isGenerating, isSaving } = useDesignResult();

    const steps = useMemo(() => [
        {
            id: 'intro',
            title: 'Intro',
            content: ({ next }: WorkflowPagedStepController) => <IntroStep onNext={next} />
        },
        {
            id: 'details',
            title: 'Trial Design Details',
            content: ({ next, lockForward }: WorkflowPagedStepController) => (
                <DesignDetailsStep
                    onOpenPrepHelp={() => setShowPrepHelp(true)}
                    onSuccess={next}
                    onLockForward={() => {
                        lockForward();
                        updateField('designResult', null);
                    }}
                />
            )
        },
        {
            id: 'review',
            title: 'Review Designed Trial',
            content: ({ next }: WorkflowPagedStepController) => (
                <ReviewDesignStep onSuccess={next} />
            )
        },
        {
            id: 'complete',
            title: 'Complete',
            content: <CompleteStep />
        }
    ], [updateField]);

    return (
        <div className="well">
            <form className="form-horizontal" id="create_new_trial_form" name="create_new_trial_form" onSubmit={e => e.preventDefault()}>
                <style>{`
                    .form-horizontal .control-label {
                        text-align: right;
                        margin-bottom: 0;
                        padding-top: var(--padding-md);
                        padding-right: var(--padding-lg);
                    }
                `}</style>

                <WorkflowPaged
                    id="trial_design_workflow"
                    steps={steps}
                    urlParam="step"
                    maxStep={maxStep}
                    onMaxStepChange={setMaxStep}
                />

                <PartialRepHelpModal show={showPrepHelp} onClose={() => setShowPrepHelp(false)} />
            </form>

            <WorkingModal active={isGenerating || isSaving} />
        </div>
    );
};

export const AddTrialContainer: React.FC<ServerProps> = (props) => {
    return (
        <TrialFormProvider serverProps={props}>
            <BreedbaseListsProvider>
                <DesignResultProvider>
                    <AddTrialApp />
                </DesignResultProvider>
            </BreedbaseListsProvider>
        </TrialFormProvider>
    );
};

export const init = (containerId: string, props: ServerProps) => {
    const container = document.getElementById(containerId);
    if (container) {
        const root = createRoot(container);
        root.render(<AddTrialContainer {...props} />);
    }
};