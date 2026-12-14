<template>
  <div class="sticky top-2 left-0 h-0 z-30 flex justify-end items-start pr-6">
    <div
      class="flex items-center p-1 bg-white shadow-lg rounded-lg border border-neutral-200"
      style="width: 260px"
      @mousedown.stop
      @pointerdown.stop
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
        class="p-1 rounded-md"
        :class="matches.length ? 'hover:bg-neutral-100' : 'opacity-50 cursor-not-allowed'"
        :disabled="!matches.length"
        @click.prevent="previousMatch"
      >
        <IconChevronUp class="w-4 h-4" />
      </button>
      <button
        class="p-1 rounded-md"
        :class="matches.length ? 'hover:bg-neutral-100' : 'opacity-50 cursor-not-allowed'"
        :disabled="!matches.length"
        @click.prevent="nextMatch"
      >
        <IconChevronDown class="w-4 h-4" />
      </button>
      <button
        class="p-1 rounded-md hover:bg-neutral-100"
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
import Field from './field'
import FieldType from './field_type'
import { IconSearch, IconChevronUp, IconChevronDown, IconX } from '@tabler/icons-vue'
import { markRaw } from 'vue'

export default {
  name: 'TemplateSearch',
  components: {
    IconSearch,
    IconChevronUp,
    IconChevronDown,
    IconX
  },
  inject: ['t', 'baseFetch', 'selectedAreasRef', 'getFieldTypeIndex'],
  props: {
    template: {
      type: Object,
      required: true
    },
    selectedSubmitter: {
      type: Object,
      required: true
    },
    modelValue: {
      type: String,
      required: false,
      default: ''
    }
  },
  emits: ['close', 'scroll-to-area', 'update:model-value'],
  data () {
    return {
      currentIndex: 0,
      pageTextsIndex: {},
      visiblePageEls: new Set()
    }
  },
  computed: {
    fieldNames: FieldType.computed.fieldNames,
    fieldLabels: FieldType.computed.fieldLabels,
    regexp () {
      const query = this.modelValue.trim()

      if (!query) return null

      return new RegExp(query.replace(/[.*+?^${}()|[\]\\]/g, '\\$&').replace(/\s+/g, '\\s+'), 'gi')
    },
    matches () {
      if (!this.regexp) return []

      const matches = []
      const fieldAreasIndex = {}
      const fieldsWithoutAreas = []

      this.template.fields.forEach((field) => {
        if ((field.name || this.buildDefaultName(field)).search(this.regexp) === -1) return

        if (field.areas?.length) {
          field.areas.forEach((area) => {
            fieldAreasIndex[area.attachment_uuid] ||= {}
            fieldAreasIndex[area.attachment_uuid][area.page] ||= []
            fieldAreasIndex[area.attachment_uuid][area.page].push({ type: 'field', field, area, x: area.x, y: area.y, h: area.h })
          })
        } else if (field.submitter_uuid === this.selectedSubmitter.uuid) {
          fieldsWithoutAreas.push({ type: 'field', field })
        }
      })

      this.template.schema.forEach((item) => {
        const attachmentUuid = item.attachment_uuid
        const pages = this.pageTextsIndex[attachmentUuid] || {}
        const areaPages = fieldAreasIndex[attachmentUuid] || {}
        const pageNumbers = [...new Set([...Object.keys(pages), ...Object.keys(areaPages)])].map(Number).sort((a, b) => a - b)

        pageNumbers.forEach((page) => {
          const pageMatches = [...(areaPages[page] || [])]

          if (pages[page]) {
            for (const match of pages[page].text.matchAll(this.regexp)) {
              const segments = this.buildMatchSegments(pages[page], match.index, match.index + match[0].length)
              const { run, from } = segments[0]

              pageMatches.push({ type: 'text', attachmentUuid, page, segments, x: run.x + run.w * from / run.text.length, y: run.y, h: run.h })
            }
          }

          matches.push(...pageMatches.sort(this.compareByLine))
        })
      })

      matches.push(...fieldsWithoutAreas)

      return matches
    },
    pageHighlights () {
      const index = {}
      const currentMatch = this.matches[this.currentIndex]

      this.matches.forEach((match, matchIndex) => {
        if (match.type !== 'text') return

        const key = `${match.attachmentUuid}-${match.page}`

        if (!(key in index)) {
          const el = this.$el.getRootNode().querySelector(`#pages_container [data-document-uuid="${match.attachmentUuid}"] [data-page="${match.page}"]`)
          const isCurrentPage = currentMatch?.attachmentUuid === match.attachmentUuid && currentMatch.page === match.page

          index[key] = el && (isCurrentPage || this.visiblePageEls.has(el)) ? { key, el, rects: [] } : null
        }

        if (!index[key]) return

        match.segments.forEach(({ run, from, to }) => {
          index[key].rects.push({ ...this.measureRunRange(run, from, to), y: run.y, h: run.h, isCurrent: matchIndex === this.currentIndex })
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

    this.observePages()
    this.loadTextRuns()
    this.focusInput()
  },
  beforeUnmount () {
    this.intersectionObserver.disconnect()

    this.highlight?.clear()
    this.currentHighlight?.clear()

    window.CSS?.highlights?.delete('builder-search')
    window.CSS?.highlights?.delete('builder-search-current')
  },
  methods: {
    buildDefaultName: Field.methods.buildDefaultName,
    onQueryInput (event) {
      this.$emit('update:model-value', event.target.value)

      this.$nextTick(() => this.selectMatch(0))
    },
    reload () {
      this.loadTextRuns()

      this.$nextTick(this.observePages)
    },
    focusInput () {
      this.$refs.input.focus()
      this.$refs.input.select()
    },
    onInputKeydown (event) {
      if ((event.ctrlKey || event.metaKey) && event.key === 'f') {
        event.preventDefault()

        this.focusInput()
      }
    },
    observePages () {
      this.$el.getRootNode().querySelectorAll('#pages_container [data-page]').forEach((el) => {
        this.intersectionObserver.observe(el)
      })
    },
    loadTextRuns () {
      const query = new URLSearchParams(this.template.schema.map((item) => ['attachment_uuids[]', item.attachment_uuid]))

      return this.baseFetch(`/templates/${this.template.id}/documents_metadata?${query}`).then(async (resp) => {
        const textRuns = resp.ok ? (await resp.json()).text_runs : {}
        const pageTextsIndex = {}

        Object.entries(textRuns).forEach(([attachmentUuid, pages]) => {
          pageTextsIndex[attachmentUuid] = {}

          Object.entries(pages).forEach(([page, runs]) => {
            pageTextsIndex[attachmentUuid][page] = this.buildPageText(runs)
          })
        })

        this.pageTextsIndex = markRaw(pageTextsIndex)

        if (this.regexp) this.selectMatch(0)
      })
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
      const root = this.$el.getRootNode()

      if (match?.type === 'field') {
        root.querySelector(`#fields_list_container [data-uuid="${match.field.uuid}"]`)?.scrollIntoView({ block: 'nearest' })
      }

      if (match?.area) {
        this.$emit('scroll-to-area', match.area)
      } else {
        this.selectedAreasRef.value = []
      }

      this.$nextTick(() => {
        if (match?.type === 'text') {
          root.querySelector('[data-search-current="true"]')?.scrollIntoView({ block: 'center' })
        }

        this.updateFieldHighlights()
      })
    },
    updateFieldHighlights () {
      if (!window.CSS?.highlights) return

      const ranges = []
      const currentRanges = []

      if (this.regexp) {
        const currentMatch = this.matches[this.currentIndex]
        const fieldUuids = new Set(this.matches.filter((match) => match.type === 'field').map((match) => match.field.uuid))
        const selector = '#fields_list_container [data-uuid] span[dir="auto"], #pages_container .field-area-controls > span[dir="auto"]'

        this.$el.getRootNode().querySelectorAll(selector).forEach((el) => {
          const isAreaTitle = !!el.closest('.field-area-controls')
          const fieldUuid = isAreaTitle ? null : el.closest('[data-uuid]').dataset.uuid

          if (!isAreaTitle && !fieldUuids.has(fieldUuid)) return

          const isCurrent = currentMatch?.type === 'field' && (isAreaTitle || fieldUuid === currentMatch.field.uuid)

          el.childNodes.forEach((node) => {
            if (node.nodeType !== Node.TEXT_NODE) return

            for (const match of node.data.matchAll(this.regexp)) {
              const range = new Range()

              range.setStart(node, match.index)
              range.setEnd(node, match.index + match[0].length)

              if (isCurrent) {
                currentRanges.push(range)
              } else {
                ranges.push(range)
              }
            }
          })
        })
      }

      this.highlight ||= new window.Highlight()
      this.currentHighlight ||= new window.Highlight()

      this.highlight.clear()
      this.currentHighlight.clear()

      ranges.forEach((range) => this.highlight.add(range))
      currentRanges.forEach((range) => this.currentHighlight.add(range))

      window.CSS.highlights.set('builder-search', this.highlight)
      window.CSS.highlights.set('builder-search-current', this.currentHighlight)
    }
  }
}
</script>
