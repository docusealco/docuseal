<template>
  <div
    class="flex justify-end pointer-events-none"
    style="padding-top: 24px; padding-right: 8px"
  >
    <div
      class="flex items-center p-1 bg-white shadow-lg rounded-lg border border-neutral-200 pointer-events-auto"
      style="width: 260px"
    >
      <IconSearch class="w-4 h-4 ml-1 text-base-content/60" />
      <input
        ref="input"
        :value="modelValue"
        type="text"
        autocomplete="off"
        spellcheck="false"
        class="flex-1 min-w-0 px-2 py-1 outline-none text-sm"
        :placeholder="t('search')"
        :aria-label="t('search')"
        @input="onQueryInput"
        @keydown.stop="onInputKeydown"
        @keydown.enter.prevent="$event.shiftKey ? previousMatch() : nextMatch()"
        @keydown.esc.prevent="$emit('close')"
        @keyup.esc.stop
      >
      <span
        v-if="modelValue.trim()"
        class="text-xs text-base-content/60 mr-2"
      >{{ matches.length ? currentIndex + 1 : 0 }}/{{ matches.length }}</span>
      <span class="border-l border-neutral-200 h-4 mr-1" />
      <button
        type="button"
        class="p-1 rounded-md"
        :class="matches.length ? 'hover:bg-neutral-100' : 'opacity-50 cursor-not-allowed'"
        :disabled="!matches.length"
        @click.prevent="previousMatch"
      >
        <IconChevronUp class="w-4 h-4" />
      </button>
      <button
        type="button"
        class="p-1 rounded-md"
        :class="matches.length ? 'hover:bg-neutral-100' : 'opacity-50 cursor-not-allowed'"
        :disabled="!matches.length"
        @click.prevent="nextMatch"
      >
        <IconChevronDown class="w-4 h-4" />
      </button>
      <button
        type="button"
        class="p-1 rounded-md hover:bg-neutral-100"
        :aria-label="t('close')"
        @click.prevent="$emit('close')"
      >
        <IconX class="w-4 h-4" />
      </button>
    </div>
    <template
      v-for="page in pageHighlights"
      :key="page.key"
    >
      <Teleport :to="page.el">
        <span
          v-for="(rect, index) in page.rects"
          :key="index"
          class="absolute select-none pointer-events-none mix-blend-multiply"
          :data-search-current="rect.isCurrent"
          :style="{ left: rect.x * 100 + '%', top: rect.y * 100 + '%', width: rect.w * 100 + '%', height: rect.h * 100 + '%', backgroundColor: rect.isCurrent ? '#ff9632' : '#ffff00' }"
        />
      </Teleport>
    </template>
  </div>
</template>

<script>
import { IconSearch, IconChevronUp, IconChevronDown, IconX } from '@tabler/icons-vue'
import { markRaw } from 'vue'

export default {
  name: 'FormSearch',
  components: {
    IconSearch,
    IconChevronUp,
    IconChevronDown,
    IconX
  },
  inject: ['t'],
  props: {
    loadTextRuns: {
      type: Function,
      required: true
    },
    modelValue: {
      type: String,
      required: false,
      default: ''
    }
  },
  emits: ['close', 'update:model-value'],
  data () {
    return {
      matches: [],
      currentIndex: 0,
      pageTextsIndex: {},
      visiblePageEls: new Set()
    }
  },
  computed: {
    regexp () {
      const query = this.modelValue.trim()

      if (!query) return null

      return new RegExp(query.replace(/[.*+?^${}()|[\]\\]/g, '\\$&').replace(/\s+/g, '\\s+'), 'gi')
    },
    pageHighlights () {
      const index = {}
      const currentMatch = this.matches[this.currentIndex]

      this.matches.forEach((match) => {
        if (!match.segments) return

        const key = match.pageEl.id

        if (!(key in index)) {
          index[key] = match.pageEl === currentMatch.pageEl || this.visiblePageEls.has(match.pageEl) ? { key, el: match.pageEl, rects: [] } : null
        }

        if (!index[key]) return

        match.segments.forEach(({ run, from, to }) => {
          index[key].rects.push({ ...this.measureRunRange(run, from, to), y: run.y, h: run.h, isCurrent: match === currentMatch })
        })
      })

      return Object.values(index).filter(Boolean)
    }
  },
  created () {
    this.canvasContext = document.createElement('canvas').getContext('2d')
  },
  mounted () {
    this.intersectionObserver = new IntersectionObserver((entries) => {
      entries.forEach((entry) => {
        if (entry.isIntersecting) {
          this.visiblePageEls.add(entry.target)
        } else {
          this.visiblePageEls.delete(entry.target)
        }
      })
    })

    this.findPageElements().forEach((el) => this.intersectionObserver.observe(el))

    this.loadPageTexts()
  },
  beforeUnmount () {
    this.intersectionObserver.disconnect()

    window.CSS?.highlights?.delete('form-search')
    window.CSS?.highlights?.delete('form-search-current')
  },
  methods: {
    onQueryInput (event) {
      this.$emit('update:model-value', event.target.value)

      this.$nextTick(() => this.search())
    },
    onInputKeydown (event) {
      if ((event.ctrlKey || event.metaKey) && event.key === 'f') {
        event.preventDefault()

        this.focusInput()
      }
    },
    focusInput () {
      this.$refs.input.focus()
      this.$refs.input.select()
    },
    findPageElements () {
      return this.$el.getRootNode().querySelectorAll('#scrollbox [id^="page-"]')
    },
    loadPageTexts () {
      return this.loadTextRuns().then((textRuns) => {
        const pageTextsIndex = {}

        Object.entries(textRuns).forEach(([attachmentUuid, pages]) => {
          pageTextsIndex[attachmentUuid] = {}

          Object.entries(pages).forEach(([page, runs]) => {
            pageTextsIndex[attachmentUuid][page] = this.buildPageText(runs)
          })
        })

        this.pageTextsIndex = markRaw(pageTextsIndex)

        this.search()
      })
    },
    search () {
      this.matches = markRaw(this.regexp ? this.buildMatches() : [])

      this.selectMatch(0)
    },
    buildMatches () {
      const matches = []

      this.findPageElements().forEach((pageEl) => {
        const [, attachmentUuid, page] = pageEl.id.match(/^page-(.+)-(\d+)$/)
        const pageText = this.pageTextsIndex[attachmentUuid]?.[page]
        const pageRect = pageEl.getBoundingClientRect()
        const pageMatches = []

        if (!pageRect.width) return

        if (pageText) {
          for (const match of pageText.text.matchAll(this.regexp)) {
            const segments = this.buildMatchSegments(pageText, match.index, match.index + match[0].length)
            const { run, from } = segments[0]

            pageMatches.push({ pageEl, segments, x: run.x + run.w * from / run.text.length, y: run.y, h: run.h })
          }
        }

        this.buildValueMatches(pageEl).forEach((match) => {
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

      return matches
    },
    buildValueMatches (pageEl) {
      const matches = []

      pageEl.querySelectorAll('field-value, .field-area').forEach((el) => {
        const walker = document.createTreeWalker(el, NodeFilter.SHOW_TEXT)

        while (walker.nextNode()) {
          const node = walker.currentNode

          if (node.parentElement.closest('.field-area-active-label, .text-gray-400')) continue

          for (const match of node.data.matchAll(this.regexp)) {
            const range = new Range()

            range.setStart(node, match.index)
            range.setEnd(node, match.index + match[0].length)

            if (range.getClientRects().length) matches.push({ range })
          }
        }
      })

      return matches
    },
    compareByLine (a, b) {
      const aCenterY = a.y + a.h / 2
      const bCenterY = b.y + b.h / 2

      if (Math.abs(aCenterY - bCenterY) < Math.min(a.h, b.h) / 2) {
        return a.x - b.x
      }

      return aCenterY - bCenterY
    },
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
    },
    buildMatchSegments (pageText, start, end) {
      const segments = []

      for (const { run, start: runStart } of pageText.segments) {
        const runEnd = runStart + run.text.length

        if (runEnd <= start) continue
        if (runStart >= end) break

        segments.push({ run, from: Math.max(start, runStart) - runStart, to: Math.min(end, runEnd) - runStart })
      }

      return segments
    },
    measureRunRange (run, from, to) {
      const totalWidth = this.canvasContext.measureText(run.text).width

      if (!totalWidth) return { x: run.x, w: run.w }

      const startWidth = this.canvasContext.measureText(run.text.slice(0, from)).width
      const endWidth = this.canvasContext.measureText(run.text.slice(0, to)).width

      return { x: run.x + run.w * startWidth / totalWidth, w: run.w * (endWidth - startWidth) / totalWidth }
    },
    nextMatch () {
      if (this.matches.length) {
        this.selectMatch((this.currentIndex + 1) % this.matches.length)
      }
    },
    previousMatch () {
      if (this.matches.length) {
        this.selectMatch((this.currentIndex - 1 + this.matches.length) % this.matches.length)
      }
    },
    selectMatch (index) {
      this.currentIndex = index

      const match = this.matches[index]

      this.updateValueHighlights()

      if (match?.range) {
        match.range.startContainer.parentElement.scrollIntoView({ block: 'center' })
      }

      this.$nextTick(() => {
        if (match?.segments) {
          match.pageEl.querySelector('[data-search-current="true"]')?.scrollIntoView({ block: 'center' })
        }
      })
    },
    updateValueHighlights () {
      if (!window.CSS?.highlights) return

      const currentMatch = this.matches[this.currentIndex]
      const highlight = new window.Highlight()
      const currentHighlight = new window.Highlight()

      this.matches.forEach((match) => {
        if (match.range) {
          (match === currentMatch ? currentHighlight : highlight).add(match.range)
        }
      })

      window.CSS.highlights.set('form-search', highlight)
      window.CSS.highlights.set('form-search-current', currentHighlight)
    }
  }
}
</script>
