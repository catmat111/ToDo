import { Controller } from "@hotwired/stimulus"

// "Marcar todos" / "Nenhum" for one group of checkboxes (data-group) in the form.
export default class extends Controller {
  all({ params: { group } }) { this.set(group, true) }
  none({ params: { group } }) { this.set(group, false) }

  set(group, checked) {
    this.element.querySelectorAll(`input[type=checkbox][data-group="${group}"]`).forEach((box) => { box.checked = checked })
  }
}
