export default class extends HTMLElement {
  connectedCallback () {
    const password = prompt(this.dataset.message)

    if (password !== null) {
      const input = document.createElement('input')

      input.type = 'hidden'
      input.name = 'password'
      input.value = password

      this.form.append(input)

      this.form.requestSubmit()
    } else {
      window.Turbo.cache.clear()
      window.Turbo.visit(location.href, { action: 'replace' })
    }

    this.remove()
  }

  get form () {
    return this.closest('form')
  }
}
