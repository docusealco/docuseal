export default class extends HTMLElement {
  connectedCallback () {
    if (this.button) {
      this.button.addEventListener('click', () => {
        this.setCookie(this.dataset.value)
      })
    } else {
      this.checkbox.addEventListener('change', () => {
        this.setCookie(this.checkbox.checked ? '1' : '0')
      })
    }
  }

  setCookie (value) {
    const expirationDate = new Date()

    expirationDate.setFullYear(expirationDate.getFullYear() + 10)

    const expires = expirationDate.toUTCString()

    document.cookie = this.dataset.key + '=' + value + '; expires=' + expires + '; path=/'
  }

  get button () {
    return this.querySelector('button, label')
  }

  get checkbox () {
    return this.querySelector('input[type="checkbox"]')
  }
}
