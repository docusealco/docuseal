export default class extends HTMLElement {
  connectedCallback () {
    this.addEventListener('focusin', this.onFocusIn)
    this.addEventListener('focusout', this.onFocusOut)
  }

  disconnectedCallback () {
    this.removeEventListener('focusin', this.onFocusIn)
    this.removeEventListener('focusout', this.onFocusOut)
  }

  onFocusIn = () => {
    this.maskedToken = this.input.value
    this.input.value = this.dataset.token
    this.input.select()
  }

  onFocusOut = () => {
    this.input.value = this.maskedToken
  }

  get input () {
    return this.querySelector('input')
  }
}
