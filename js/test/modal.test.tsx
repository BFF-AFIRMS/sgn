import test from 'tape';

import { Modal } from '../source/include/@generic/components/Modal';
import { act, render } from '../test_utils/rtl';

const dialogOf = (container: HTMLElement): HTMLDialogElement =>
    container.querySelector('dialog') as HTMLDialogElement;

test('Modal - mirrors the show prop onto the dialog', t => {
    const { container, rerender } = render(t, <Modal show={false} title="Title">body</Modal>);
    const dialog = dialogOf(container);

    t.ok(dialog, 'renders a dialog element');
    t.equal(dialog.open, false, 'closed while show is false');

    rerender(<Modal show={true} title="Title">body</Modal>);
    t.equal(dialog.open, true, 'open once show is true');

    rerender(<Modal show={false} title="Title">body</Modal>);
    t.equal(dialog.open, false, 'closed again once show is false');
    t.end();
});

test('Modal - Escape asks the parent and leaves the element open', t => {
    let dismissed = 0;
    const { container } = render(
        t,
        <Modal show onDismiss={() => { dismissed += 1; }} title="Title">body</Modal>,
    );
    const dialog = dialogOf(container);

    const cancel = new Event('cancel', { cancelable: true });
    act(() => { dialog.dispatchEvent(cancel); });

    t.equal(dismissed, 1, 'reports the dismissal to the parent');
    t.ok(cancel.defaultPrevented, 'prevents the native close, so show cannot go stale');
    t.equal(dialog.open, true, 'stays open until the parent says otherwise');
    t.end();
});

test('Modal - Escape is swallowed when there is no onDismiss', t => {
    const { container } = render(t, <Modal show title="Title">body</Modal>);
    const dialog = dialogOf(container);

    const cancel = new Event('cancel', { cancelable: true });
    act(() => { dialog.dispatchEvent(cancel); });

    t.ok(cancel.defaultPrevented, 'prevents the native close');
    t.equal(dialog.open, true, 'a non-dismissable dialog cannot be escaped');
    t.end();
});

test('Modal - onClose fires when the dialog closes', t => {
    // Inline callbacks, like every real call site: their identity changes on
    // every render, which a re-subscribing listener would not survive.
    let closed = 0;
    const { rerender } = render(
        t,
        <Modal show onClose={() => { closed += 1; }} title="Title">body</Modal>,
    );

    t.equal(closed, 0, 'nothing reported while open');

    rerender(<Modal show={false} onClose={() => { closed += 1; }} title="Title">body</Modal>);
    t.equal(closed, 1, 'notifies the parent that the dialog closed');
    t.end();
});

test('Modal - the title supplies the accessible name', t => {
    const { container } = render(t, <Modal show title="Plot details">body</Modal>);
    const dialog = dialogOf(container);
    const labelledBy = dialog.getAttribute('aria-labelledby');

    t.ok(labelledBy, 'references a labelling element');
    t.equal(
        document.getElementById(labelledBy ?? '')?.textContent,
        'Plot details',
        'the label is the title',
    );
    t.end();
});

test('Modal - label is used when there is no title', t => {
    const { container } = render(t, <Modal show label="Working">body</Modal>);
    const dialog = dialogOf(container);

    t.equal(dialog.getAttribute('aria-label'), 'Working', 'labels a heading-less dialog');
    t.equal(dialog.getAttribute('aria-labelledby'), null, 'does not also reference a heading');
    t.end();
});

