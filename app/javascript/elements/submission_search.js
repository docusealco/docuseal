import { actionable } from '@github/catalyst/lib/actionable'
import { target, targetable } from '@github/catalyst/lib/targetable'

export default actionable(targetable(class extends HTMLElement {
  static [target.static] = ['input', 'counter', 'previousButton', 'nextButton']

  connectedCallback () {
    this.partiesView = document.getElementById('parties_view')
    this.pageEls = document.querySelectorAll('#document_view page-container')

    this.isOpen = false
    this.matches = []
    this.currentIndex = 0
    this.pageTextsIndex = {}
    this.rectEls = []
    this.visiblePageEls = new Set()

    this.intersectionObserver = new IntersectionObserver((entries) => {
      entries.forEach((entry) => {
        if (entry.isIntersecting) {
          this.visiblePageEls.add(entry.target)
        } else {
          this.visiblePageEls.delete(entry.target)
        }
      })

      this.renderPageHighlights()
    })

    window.addEventListener('keydown', this.onWindowKeydown)
  }

  disconnectedCallback () {
    window.removeEventListener('keydown', this.onWindowKeydown)

    this.intersectionObserver.disconnect()
    this.rectEls.forEach((el) => el.remove())

    window.CSS?.highlights?.delete('builder-search')
    window.CSS?.highlights?.delete('builder-search-current')
  }

  onWindowKeydown = (event) => {
    if ((event.ctrlKey || event.metaKey) && event.key === 'f' && !document.getElementById('modal').childElementCount) {
      event.preventDefault()

      this.open()
    } else if (event.key === 'Escape' && this.isOpen) {
      this.close()
    }
  }

  onInputKeydown (event) {
    if (event.key === 'Enter') {
      event.preventDefault()

      if (event.shiftKey) {
        this.previousMatch()
      } else {
        this.nextMatch()
      }
    } else if (event.key === 'Escape') {
      event.preventDefault()

      this.close()
    }
  }

  open () {
    if (!this.isOpen) {
      this.isOpen = true

      this.classList.replace('hidden', 'flex')
      this.pageEls.forEach((el) => this.intersectionObserver.observe(el))

      this.loadPromise ||= this.loadTextRuns()

      this.search()
    }

    this.input.focus()
    this.input.select()
  }

  close () {
    this.isOpen = false

    this.classList.replace('flex', 'hidden')
    this.intersectionObserver.disconnect()
    this.visiblePageEls.clear()

    this.regexp = null
    this.matches = []

    this.render()
  }

  loadTextRuns () {
    return fetch(this.dataset.src).then(async (resp) => {
      const textRuns = resp.ok ? (await resp.json()).text_runs : {}

      Object.entries(textRuns).forEach(([attachmentUuid, pages]) => {
        this.pageTextsIndex[attachmentUuid] = {}

        Object.entries(pages).forEach(([page, runs]) => {
          this.pageTextsIndex[attachmentUuid][page] = this.buildPageText(runs)
        })
      })

      if (this.regexp) this.search()
    })
  }

  search () {
    const query = this.input.value.trim()

    this.regexp = query ? new RegExp(query.replace(/[.*+?^${}()|[\]\\]/g, '\\$&').replace(/\s+/g, '\\s+'), 'gi') : null
    this.matches = this.regexp ? this.buildMatches() : []

    this.selectMatch(0)
  }

  buildMatches () {
    const matches = []

    this.pageEls.forEach((pageEl) => {
      const [, attachmentUuid, page] = pageEl.id.match(/^page-(.+)-(\d+)$/)
      const pageText = this.pageTextsIndex[attachmentUuid]?.[page]
      const pageRect = pageEl.getBoundingClientRect()
      const pageMatches = []

      if (pageText) {
        for (const match of pageText.text.matchAll(this.regexp)) {
          const segments = this.buildMatchSegments(pageText, match.index, match.index + match[0].length)
          const { run, from } = segments[0]

          pageMatches.push({ pageEl, segments, x: run.x + run.w * from / run.text.length, y: run.y, h: run.h })
        }
      }

      this.buildRangeMatches(pageEl.querySelectorAll('field-value')).forEach((match) => {
        const rect = match.range.getBoundingClientRect()

        pageMatches.push({
          ...match,
          x: (rect.left - pageRect.left) / pageRect.width,
          y: (rect.top - pageRect.top) / pageRect.height,
          h: rect.height / pageRect.height
        })
      })

      matches.push(...pageMatches.sort(this.compareByLine))
    })

    matches.push(...this.buildRangeMatches([this.partiesView]))

    return matches
  }

  buildRangeMatches (elements) {
    const matches = []

    elements.forEach((el) => {
      const walker = document.createTreeWalker(el, NodeFilter.SHOW_TEXT)

      while (walker.nextNode()) {
        const node = walker.currentNode

        if (node.parentElement.closest('.btn')) continue

        for (const match of node.data.matchAll(this.regexp)) {
          const range = new Range()

          range.setStart(node, match.index)
          range.setEnd(node, match.index + match[0].length)

          if (range.getClientRects().length) matches.push({ range })
        }
      }
    })

    return matches
  }

  compareByLine (a, b) {
    const aCenterY = a.y + a.h / 2
    const bCenterY = b.y + b.h / 2

    if (Math.abs(aCenterY - bCenterY) < Math.min(a.h, b.h) / 2) {
      return a.x - b.x
    }

    return aCenterY - bCenterY
  }

  buildPageText (runs) {
    const sortedRuns = runs.filter((run) => run.text).sort(this.compareByLine)
    const segments = []

    let text = ''

    sortedRuns.forEach((run, index) => {
      const prevRun = sortedRuns[index - 1]

      if (prevRun && !/\s$/.test(text) && !/^\s/.test(run.text)) {
        const isSameLine = Math.abs((prevRun.y + prevRun.h / 2) - (run.y + run.h / 2)) < Math.min(prevRun.h, run.h) / 2

        if (!isSameLine || run.x - (prevRun.x + prevRun.w) > run.h * 0.2) {
          text += ' '
        }
      }

      segments.push({ run, start: text.length })

      text += run.text
    })

    return { text, segments }
  }

  buildMatchSegments (pageText, start, end) {
    const segments = []

    for (const { run, start: runStart } of pageText.segments) {
      const runEnd = runStart + run.text.length

      if (runEnd <= start) continue
      if (runStart >= end) break

      segments.push({ run, from: Math.max(start, runStart) - runStart, to: Math.min(end, runEnd) - runStart })
    }

    return segments
  }

  measureRunRange (run, from, to) {
    this.canvasContext ||= document.createElement('canvas').getContext('2d')

    const totalWidth = this.canvasContext.measureText(run.text).width

    if (!totalWidth) return { x: run.x, w: run.w }

    const startWidth = this.canvasContext.measureText(run.text.slice(0, from)).width
    const endWidth = this.canvasContext.measureText(run.text.slice(0, to)).width

    return { x: run.x + run.w * startWidth / totalWidth, w: run.w * (endWidth - startWidth) / totalWidth }
  }

  nextMatch () {
    if (this.matches.length) {
      this.selectMatch((this.currentIndex + 1) % this.matches.length)
    }
  }

  previousMatch () {
    if (this.matches.length) {
      this.selectMatch((this.currentIndex - 1 + this.matches.length) % this.matches.length)
    }
  }

  selectMatch (index) {
    this.currentIndex = index

    this.render()

    const match = this.matches[index]

    if (match?.segments) {
      this.currentRectEl.scrollIntoView({ block: 'center' })
    } else if (match) {
      match.range.startContainer.parentElement.scrollIntoView({ block: 'center' })
    }
  }

  render () {
    const currentMatch = this.matches[this.currentIndex]

    this.counter.textContent = `${this.matches.length ? this.currentIndex + 1 : 0}/${this.matches.length}`
    this.counter.classList.toggle('hidden', !this.regexp)

    this.previousButton.disabled = !this.matches.length
    this.nextButton.disabled = !this.matches.length

    if (window.CSS?.highlights) {
      const highlight = new window.Highlight()
      const currentHighlight = new window.Highlight()

      this.matches.forEach((match) => {
        if (match.range) {
          (match === currentMatch ? currentHighlight : highlight).add(match.range)
        }
      })

      window.CSS.highlights.set('builder-search', highlight)
      window.CSS.highlights.set('builder-search-current', currentHighlight)
    }

    this.renderPageHighlights()
  }

  renderPageHighlights () {
    const currentMatch = this.matches[this.currentIndex]

    this.rectEls.forEach((el) => el.remove())
    this.rectEls = []
    this.currentRectEl = null

    this.matches.forEach((match) => {
      if (!match.segments) return
      if (match.pageEl !== currentMatch.pageEl && !this.visiblePageEls.has(match.pageEl)) return

      match.segments.forEach(({ run, from, to }) => {
        const { x, w } = this.measureRunRange(run, from, to)
        const el = document.createElement('span')

        el.className = 'absolute select-none pointer-events-none mix-blend-multiply'

        el.style.left = x * 100 + '%'
        el.style.top = run.y * 100 + '%'
        el.style.width = w * 100 + '%'
        el.style.height = run.h * 100 + '%'
        el.style.backgroundColor = match === currentMatch ? '#ff9632' : '#ffff00'

        match.pageEl.append(el)

        this.rectEls.push(el)

        if (match === currentMatch) this.currentRectEl ||= el
      })
    })
  }
}))
