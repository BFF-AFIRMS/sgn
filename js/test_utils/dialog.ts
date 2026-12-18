/**
 * A minimal `<dialog>` for JSDOM.
 *
 * JSDOM 28 parses `HTMLDialogElement` and reflects its `open` attribute, but
 * implements none of its methods: `show`, `showModal` and `close` are all
 * undefined (jsdom/lib/jsdom/living/nodes/HTMLDialogElement-impl.js is an empty
 * class).
 * 
 * This stub provides the parts `<Modal />` actually binds to -- the
 * `open` state and the `cancel` / `close` events.
 * 
 * Everything that depends on actual modal behavior (stacking, the backdrop,
 * focus containment, Escape producing a `cancel`) has to be verified in Selenium.
 */

interface DialogPrototype {
    show?: () => void;
    showModal?: () => void;
    close?: (returnValue?: string) => void;
}

const installDialogSupport = (): void => {
    const prototype = window.HTMLDialogElement?.prototype as DialogPrototype | undefined;
    if (!prototype || typeof prototype.showModal === 'function') {
        return;
    }

    prototype.show = function (this: HTMLDialogElement) {
        this.open = true;
    };

    prototype.showModal = function (this: HTMLDialogElement) {
        this.open = true;
    };

    prototype.close = function (this: HTMLDialogElement, returnValue?: string) {
        if (!this.open) {
            return;
        }

        this.open = false;
        if (returnValue !== undefined) {
            this.returnValue = returnValue;
        }
        this.dispatchEvent(new window.Event('close'));
    };
};

installDialogSupport();
