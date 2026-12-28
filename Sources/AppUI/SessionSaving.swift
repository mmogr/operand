import Worksheet

/// Saving on the session: every change and every answer gives the present
/// worksheet to the store, in the order they were made, and the store saves
/// the latest soon after (`WorksheetSaving`). What is said about the file
/// the worksheet was opened from is shown until it is dismissed, and what is
/// said about saving while the latest save has failed (`SavingNotice`).
extension Session {
    /// Saves the latest worksheet now, as when the app leaves the screen.
    public func saveNow() {
        let (saving, previous) = (saving, lastSave)
        lastSave = start {
            await previous?.value
            await saving.saveNow()
        }
    }

    /// Dismisses what is said about the file the worksheet was opened from.
    public func dismissOpeningSentence() {
        openingSentence = nil
    }

    /// Gives the present worksheet to the store, once the one before has
    /// reached it.
    func save() {
        let (saving, previous, worksheet) = (saving, lastSave, history.present)
        lastSave = start {
            await previous?.value
            await saving.changed(worksheet)
        }
    }

    /// Follows what the store says about saving, for as long as the session
    /// is kept. What it says is shown above the list of lines, which is as much
    /// shorter while it shows, so it is taken in through `takingInSaving`.
    func watch(_ saving: any WorksheetSaving) {
        Task { [weak self] in
            for await sentence in await saving.sentences() {
                guard let self else { return }
                if sentence != self.savingSentence { self.takingInSaving { self.savingSentence = sentence } }
            }
        }
    }
}
