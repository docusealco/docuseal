# frozen_string_literal: true

module Templates
  module DetectFields
    module_function

    TextFieldBox = Struct.new(:x, :y, :w, :h) do
      def endy
        @endy ||= y + h
      end

      def endx
        @endx ||= x + w
      end
    end

    PageNode = Struct.new(:prev, :next, :elem, :page, :attachment_uuid)

    LayoutText = Struct.new(:x, :endx, :baseline_y, :center_y, :content)
    LayoutField = Struct.new(:x, :endx, :baseline_y, :field)

    LAYOUT_COLUMNS = 170
    LAYOUT_BLANK_REGEXP = /_{3,}|\.{4,}|…{2,}/
    LAYOUT_BLANK_SEARCH_CHARS = 8
    LAYOUT_CONTEXT_ROWS = 4
    LAYOUT_HEAD_ROWS = 6
    LAYOUT_ROW_THRESHOLD = 4.0
    LAYOUT_LINE_HEIGHT = 24.0
    LAYOUT_PLACEHOLDER_LENGTH = 12
    LAYOUT_CHECKBOX_GLYPHS = '☐□▢◻❑❏'
    LAYOUT_CHECKBOX_REGEXP = /\A[#{LAYOUT_CHECKBOX_GLYPHS}\u20DE\s]+\z/
    LAYOUT_CHECKBOX_GLYPH_REGEXP = /[#{LAYOUT_CHECKBOX_GLYPHS}]/
    LAYOUT_CHECKBOX_GLYPH_DISTANCE = 6
    LAYOUT_CHECKBOX_MARGIN = 0.005
    LAYOUT_CAPTION_OVERLAP = 0.01
    LAYOUT_CAPTION_MAX_GAP = 0.05
    LAYOUT_MIN_GAP = 3
    LAYOUT_OMITTED = "...\n"

    DATE_REGEXP = /
      (?:
          date
        | signed\sat
        | datum
      )[:_\s-]*\z
    /ix

    NUMBER_REGEXP = /
      (?:
          price
        | \$
        | €
        | total
        | quantity
        | prix
        | quantité
        | preis
        | summe
        | gesamt(?:betrag)?
        | menge
        | anzahl
        | stückzahl
      )[:_\s-]*\z
    /ix

    SIGNATURE_REGEXP = /
      (?:
          signature
        | sign\shere
        | \bsign
        | signez\sici
        | signer\sici
        | unterschrift
        | unterschreiben
        | unterzeichnen
      )[:_\s-]*\z
    /ix

    # rubocop:disable Metrics, Style
    def call(io, attachment: nil, confidence: 0.35, temperature: 1, inference: Templates::ImageToFields, nms: 0.1,
             nmm: 0.5, split_page: false, aspect_ratio: true, padding: 20, regexp_type: true, page_number: nil, &)
      fields, head_node =
        if attachment&.image?
          process_image_attachment(io, attachment:, confidence:, nms:, nmm:, split_page:, inference:,
                                       temperature:, aspect_ratio:, padding:, page_number:, &)
        else
          process_pdf_attachment(io, attachment:, confidence:, nms:, nmm:, split_page:, inference:,
                                     temperature:, aspect_ratio:, regexp_type:, padding:, page_number:, &)
        end

      [fields, head_node]
    end

    def process_image_attachment(io, attachment:, confidence:, nms:, nmm:, temperature:, inference:,
                                 split_page: false, aspect_ratio: false, padding: nil, page_number: nil)
      return [[], nil] if page_number && page_number != 0

      image = ImageUtils.load_vips(io.read)

      fields = inference.call(image, confidence:, nms:, nmm:, split_page:,
                                     temperature:, aspect_ratio:, padding:)

      fields = sort_fields(fields, y_threshold: 10.0 / image.height)

      fields = fields.map do |f|
        {
          uuid: SecureRandom.uuid,
          type: f.type,
          required: f.type == 'signature',
          preferences: {},
          areas: [{
            x: f.x,
            y: f.y,
            w: f.w,
            h: f.h,
            page: 0,
            attachment_uuid: attachment&.uuid
          }]
        }
      end

      yield [attachment&.uuid, 0, fields] if block_given?

      [fields, nil]
    end

    def process_pdf_attachment(io, attachment:, confidence:, nms:, nmm:, temperature:, inference:,
                               split_page: false, aspect_ratio: false, padding: nil, regexp_type: false,
                               page_number: nil)
      doc = Pdfium::Document.open_bytes(io.read)

      head_node = PageNode.new(elem: ''.b, page: 0, attachment_uuid: attachment&.uuid)
      tail_node = head_node

      page_indexes = page_number ? [page_number] : (0...doc.page_count).to_a

      prep_opts  = { aspect_ratio:, padding:, split_page: }
      infer_opts = { confidence: confidence / 3.0, nms:, nmm:, temperature: }

      image = prepare_page_image(doc.get_page(page_indexes.first), inference:, padding:)
      current_args = inference.prepare_input(image, **prep_opts)
      current_wait = inference.enqueue(**current_args, **infer_opts)

      all_fields = []

      page_indexes.each_with_index do |current_page_number, i|
        next_n = page_indexes[i + 1]

        next_image = next_n ? prepare_page_image(doc.get_page(next_n), inference:, padding:) : nil
        next_args  = next_image ? inference.prepare_input(next_image, **prep_opts) : nil

        outputs = current_wait.call

        next_wait = next_args ? inference.enqueue(**next_args, **infer_opts) : nil

        fields = inference.process_outputs(outputs, **current_args, **infer_opts)

        current_page = doc.get_page(current_page_number)

        fields = sort_fields(fields, y_threshold: 10.0 / current_args[:image].height)

        text_fields = extract_text_fields_from_page(current_page)
        line_fields = extract_line_fields_from_page(current_page)

        fields = increase_confidence_for_overlapping_fields(fields, text_fields, confidence:)
        fields = increase_confidence_for_overlapping_fields(fields, line_fields, confidence:)

        fields = fields.reject { |f| f.confidence < confidence }

        field_nodes, tail_node = build_layout_page_nodes(current_page, fields, tail_node,
                                                         attachment_uuid: attachment&.uuid)

        page_fields = field_nodes.map do |node|
          field = node.elem

          type = regexp_type ? type_from_page_node(node) : field.type

          {
            uuid: SecureRandom.uuid,
            type:,
            required: type == 'signature',
            preferences: {},
            areas: [{
              x: field.x, y: field.y,
              w: field.w, h: field.h,
              page: current_page_number,
              attachment_uuid: attachment&.uuid
            }]
          }
        end

        yield [attachment&.uuid, current_page_number, page_fields] if block_given?

        all_fields.concat(page_fields)

        current_args = next_args
        current_wait = next_wait
      ensure
        current_page&.close
      end

      print_debug(head_node) if Rails.env.development?

      [all_fields, head_node]
    ensure
      doc.close
    end

    def prepare_page_image(page, inference:, padding:)
      size_key = page.width > page.height ? :width : :height
      size = padding ? inference.resolution * 1.5 : inference.resolution

      data, width, height = page.render_to_bitmap(size_key => size)

      Vips::Image.new_from_memory_copy(data, width, height, 4, :uchar)
    end

    def sort_fields(fields, y_threshold: 0.01)
      fields.sort do |a, b|
        (a.endy - b.endy).abs < y_threshold ? a.x <=> b.x : a.endy <=> b.endy
      end
    end

    def print_debug(head_node)
      current_node = head_node
      index = 0
      string = ''.b

      loop do
        string <<
          if current_node.elem.is_a?(String)
            current_node.elem
          else
            "[#{current_node.elem.type == 'checkbox' ? 'Checkbox' : 'Field'}_#{index += 1}]"
          end

        current_node = current_node.next

        break unless current_node
      end

      Rails.logger.info(string)
    end

    def type_from_page_node(node)
      return node.elem.type unless node.prev.elem.is_a?(String)
      return node.elem.type unless node.elem.type == 'text'

      string = node.prev.elem

      return 'date' if string.match?(DATE_REGEXP)
      return 'signature' if string.match?(SIGNATURE_REGEXP)
      return 'number' if string.match?(NUMBER_REGEXP)

      return 'text'
    end

    def build_layout_page_nodes(page, fields, tail_node, attachment_uuid: nil)
      text_items = page.text_runs.map do |run|
        LayoutText.new(run.x, run.endx, run.endy, run.y + (run.h / 2), run.content)
      end

      text_items = reject_layout_checkbox_items(text_items, fields)

      line_fields, tall_fields = fields.partition do |field|
        field.type == 'checkbox' || field.h * page.height <= LAYOUT_LINE_HEIGHT
      end

      field_items = []

      group_layout_rows(line_fields, :endy, y_threshold: LAYOUT_ROW_THRESHOLD / page.height).each do |line|
        baseline_y = find_layout_line_y(line, text_items, page)

        line.each { |field| field_items << LayoutField.new(field.x, field.endx, baseline_y, field) }
      end

      tall_fields.each do |field|
        baseline_y = find_layout_tall_field_y(field, text_items, page)

        field_items << LayoutField.new(field.x, field.endx, baseline_y, field)
      end

      items = text_items + field_items

      rows = group_layout_rows(items, :baseline_y, y_threshold: LAYOUT_ROW_THRESHOLD / page.height)
      rows = rows.map { |row| split_layout_row(row) }

      field_row_indexes = rows.each_index.select { |index| rows[index].any?(LayoutField) }

      row_indexes = rows.each_index.select do |index|
        is_head_row = page.page_index.zero? && index < LAYOUT_HEAD_ROWS
        is_context_row = field_row_indexes.any? { |field_index| (field_index - index).abs <= LAYOUT_CONTEXT_ROWS }

        is_head_row || is_context_row
      end

      min_x = items.map(&:x).min
      prev_index = nil
      field_nodes = []

      row_indexes.each do |index|
        if (prev_index.nil? && index.positive?) || (prev_index && index - prev_index > 1)
          tail_node = append_layout_text(tail_node, LAYOUT_OMITTED, page:, attachment_uuid:)
        end

        tail_node = append_layout_row(tail_node, rows[index], field_nodes:, min_x:, page:, attachment_uuid:)

        prev_index = index
      end

      if prev_index && prev_index < rows.size - 1
        tail_node = append_layout_text(tail_node, LAYOUT_OMITTED, page:, attachment_uuid:)
      end

      [field_nodes, tail_node]
    end

    def reject_layout_checkbox_items(text_items, fields)
      checkbox_fields = fields.select { |field| field.type == 'checkbox' }

      text_items.reject do |item|
        next false unless item.content.match?(LAYOUT_CHECKBOX_REGEXP)

        center_x = (item.x + item.endx) / 2

        checkbox_fields.any? do |field|
          center_x > field.x - LAYOUT_CHECKBOX_MARGIN && center_x < field.endx + LAYOUT_CHECKBOX_MARGIN &&
            item.center_y > field.y - LAYOUT_CHECKBOX_MARGIN && item.center_y < field.endy + LAYOUT_CHECKBOX_MARGIN
        end
      end
    end

    def group_layout_rows(items, key, y_threshold:)
      rows = []

      items.sort_by { |item| item.public_send(key) }.each do |item|
        if rows.last && (item.public_send(key) - rows.last.first.public_send(key)).abs < y_threshold
          rows.last << item
        else
          rows << [item]
        end
      end

      rows
    end

    def find_layout_line_y(line, text_items, page)
      inner_blank_item = find_layout_inner_blank_item(line, text_items)

      return inner_blank_item.baseline_y if inner_blank_item

      y_threshold = LAYOUT_ROW_THRESHOLD / page.height

      max_center_y = line.map { |field| field.y + (field.h / 2) }.max
      max_endy = line.map(&:endy).max

      candidates = text_items.select do |item|
        item.baseline_y > max_center_y && item.baseline_y < max_endy + y_threshold
      end

      nearest_item = candidates.min_by do |item|
        x_gap = line.map { |field| [item.x - field.endx, field.x - item.endx, 0].max }.min

        [x_gap.round(2), (max_endy - item.baseline_y).abs]
      end

      return nearest_item.baseline_y if nearest_item

      lower_blank_item = find_layout_lower_blank_item(line, text_items, page)

      lower_blank_item ? lower_blank_item.baseline_y : max_endy
    end

    def find_layout_tall_field_y(field, text_items, page)
      inner_blank_item = find_layout_inner_blank_item([field], text_items)

      return inner_blank_item.baseline_y if inner_blank_item

      y_threshold = LAYOUT_ROW_THRESHOLD / page.height

      caption_item = text_items.select do |item|
        item.baseline_y > field.y + y_threshold && item.baseline_y < field.endy + y_threshold &&
          item.endx <= field.x + LAYOUT_CAPTION_OVERLAP && field.x - item.endx < LAYOUT_CAPTION_MAX_GAP
      end.min_by(&:baseline_y)

      return caption_item.baseline_y if caption_item

      lower_blank_item = find_layout_lower_blank_item([field], text_items, page)

      lower_blank_item ? lower_blank_item.baseline_y : field.y + (LAYOUT_LINE_HEIGHT / 2 / page.height)
    end

    def find_layout_inner_blank_item(fields, text_items)
      min_y = fields.map(&:y).min
      max_endy = fields.map(&:endy).max

      text_items.select do |item|
        item.center_y > min_y && item.center_y < max_endy && item.content.match?(LAYOUT_BLANK_REGEXP) &&
          fields.any? { |field| field.x < item.endx && item.x < field.endx }
      end.max_by(&:center_y)
    end

    def find_layout_lower_blank_item(fields, text_items, page)
      max_endy = fields.map(&:endy).max
      max_distance = LAYOUT_LINE_HEIGHT / 2 / page.height

      text_items.select do |item|
        item.center_y >= max_endy && item.center_y - max_endy < max_distance &&
          item.content.match?(LAYOUT_BLANK_REGEXP) &&
          fields.any? { |field| field.x < item.endx && item.x < field.endx }
      end.min_by(&:center_y)
    end

    def split_layout_row(row)
      items = row.dup

      row.grep(LayoutField).sort_by(&:x).each do |field_item|
        max_start_x = field_item.field.type == 'checkbox' ? field_item.endx : field_item.x

        text_item = items.find do |item|
          item.is_a?(LayoutText) && item.x < max_start_x && field_item.x < item.endx && item.content.include?(' ')
        end

        next if text_item.nil?

        glyph_index = find_layout_checkbox_glyph_index(text_item, field_item)

        if glyph_index
          word_index = (text_item.content.rindex(/\s/, glyph_index) || -1) + 1

          left_content = text_item.content[0...word_index].rstrip
          right_content = (text_item.content[word_index...glyph_index] + text_item.content[(glyph_index + 1)..]).lstrip
        else
          split_index = find_layout_split_index(text_item, field_item)

          left_content = text_item.content[0...split_index].rstrip
          right_content = text_item.content[split_index..].lstrip
        end

        items.delete(text_item)

        if left_content.present?
          items << LayoutText.new(text_item.x, field_item.x, text_item.baseline_y, text_item.center_y, left_content)
        end

        if right_content.present?
          items << LayoutText.new(field_item.x, text_item.endx, text_item.baseline_y, text_item.center_y,
                                  right_content)
        end
      end

      items
    end

    def find_layout_checkbox_glyph_index(text_item, field_item)
      return if field_item.field.type != 'checkbox'

      center_index = layout_char_index(text_item, (field_item.x + field_item.endx) / 2)

      glyph_indexes = []

      text_item.content.scan(LAYOUT_CHECKBOX_GLYPH_REGEXP) { glyph_indexes << Regexp.last_match.begin(0) }

      glyph_indexes.select { |index| (index - center_index).abs <= LAYOUT_CHECKBOX_GLYPH_DISTANCE }
                   .min_by { |index| (index - center_index).abs }
    end

    def find_layout_split_index(text_item, field_item)
      start_index = layout_char_index(text_item, field_item.x)
      end_index = layout_char_index(text_item, [field_item.endx, text_item.endx].min)

      blank_indexes = []

      text_item.content.scan(LAYOUT_BLANK_REGEXP) { blank_indexes << Regexp.last_match.begin(0) }

      blank_index =
        blank_indexes.select do |index|
          index > start_index - LAYOUT_BLANK_SEARCH_CHARS && index < end_index + LAYOUT_BLANK_SEARCH_CHARS
        end.min_by { |index| (index - start_index).abs }

      return blank_index if blank_index

      word_indexes = [0]

      text_item.content.scan(/\s+\S/) { word_indexes << (Regexp.last_match.end(0) - 1) }

      word_indexes << text_item.content.length

      word_indexes.min_by { |index| (index - start_index).abs }
    end

    def layout_char_index(text_item, page_x)
      (page_x - text_item.x) / (text_item.endx - text_item.x) * text_item.content.length
    end

    def append_layout_row(tail_node, row, field_nodes:, min_x:, page:, attachment_uuid:)
      line_length = 0

      row.sort_by { |item| [item.x, item.is_a?(LayoutField) ? 0 : 1] }.each do |item|
        column = ((item.x - min_x) * LAYOUT_COLUMNS).round

        padding =
          if line_length.zero?
            ' ' * column
          else
            ' ' * [column - line_length, LAYOUT_MIN_GAP].max
          end

        tail_node = append_layout_text(tail_node, padding, page:, attachment_uuid:)

        if item.is_a?(LayoutField)
          field_node = PageNode.new(prev: tail_node, elem: item.field, page: page.page_index, attachment_uuid:)

          tail_node.next = field_node
          tail_node = field_node

          field_nodes << field_node

          line_length += padding.length + LAYOUT_PLACEHOLDER_LENGTH
        else
          tail_node = append_layout_text(tail_node, item.content, page:, attachment_uuid:)

          line_length += padding.length + item.content.length
        end
      end

      append_layout_text(tail_node, "\n", page:, attachment_uuid:)
    end

    def append_layout_text(tail_node, text, page:, attachment_uuid:)
      if tail_node.elem.is_a?(String)
        tail_node.elem << text

        tail_node
      else
        text_node = PageNode.new(prev: tail_node, elem: ''.b << text, page: page.page_index, attachment_uuid:)

        tail_node.next = text_node

        text_node
      end
    end

    def extract_line_fields_from_page(page)
      line_thickness = 5.0 / page.height

      vertical_lines, all_horizontal_lines = page.line_nodes.partition { |line| line.tilt == 90 }

      horizontal_lines = all_horizontal_lines.reject do |h_line|
        next true if h_line.w > 0.7 && (h_line.h < 0.1 || h_line.h < 0.9)

        next false if vertical_lines.blank?

        h_x_min = h_line.x
        h_x_max = h_line.x + h_line.w
        h_y_avg = h_line.y + (h_line.h / 2)

        vertical_lines.any? do |v_line|
          v_x_avg = v_line.x + (v_line.w / 2)
          v_y_min = v_line.y
          v_y_max = v_line.y + v_line.h

          h_x_min_expanded = h_x_min - line_thickness
          h_x_max_expanded = h_x_max + line_thickness
          h_y_min_expanded = h_y_avg - line_thickness
          h_y_max_expanded = h_y_avg + line_thickness

          v_x_min_expanded = v_x_avg - line_thickness
          v_x_max_expanded = v_x_avg + line_thickness
          v_y_min_expanded = v_y_min - line_thickness
          v_y_max_expanded = v_y_max + line_thickness

          x_overlap = v_x_min_expanded <= h_x_max_expanded && v_x_max_expanded >= h_x_min_expanded
          y_overlap = h_y_min_expanded <= v_y_max_expanded && h_y_max_expanded >= v_y_min_expanded

          x_overlap && y_overlap
        end
      end

      node_index = 0

      horizontal_lines = horizontal_lines.reject do |line|
        nodes = []

        loop do
          node = page.text_nodes[node_index += 1]

          break unless node

          break if node.y > line.y

          next if node.x + node.w < line.x || line.x + line.w < node.x ||
                  node.y + node.h < line.y - node.h || line.y < node.y

          nodes << node

          next if nodes.blank?

          next_node = page.text_nodes[node_index + 1]

          break unless next_node

          break if next_node.x + next_node.w < line.x || line.x + line.w < next_node.x ||
                   next_node.y + next_node.h < line.y - next_node.h || line.y < next_node.y
        end

        next if nodes.blank?

        width = nodes.last.x + nodes.last.w - nodes.first.x

        next true if width > line.w / 2.0
      end

      horizontal_lines.each do |line|
        line.h += 4 * line_thickness
        line.y -= 4 * line_thickness
      end
    end

    def extract_text_fields_from_page(page)
      text_nodes = page.text_nodes

      field_boxes = []

      i = 0

      while i < text_nodes.length
        node = text_nodes[i]

        next i += 1 if node.content != '_'

        x1 = node.x
        y1 = node.y
        x2 = node.endx
        y2 = node.endy

        underscore_count = 1

        j = i + 1

        while j < text_nodes.length
          next_node = text_nodes[j]

          break unless next_node.content == '_'

          distance = next_node.x - x2
          height_diff = (next_node.y - y1).abs

          break if distance > 0.02 || height_diff > node.h * 0.5

          underscore_count += 1

          next_x2 = next_node.endx
          next_y2 = next_node.endy

          x2 = next_x2
          y2 = [y2, next_y2].max
          y1 = [y1, next_node.y].min

          j += 1
        end

        field_boxes << TextFieldBox.new(x: x1, y: y1, w: x2 - x1, h: y2 - y1) if underscore_count >= 2

        i = j
      end

      field_boxes
    end

    def calculate_iou(box1, box2)
      x1 = [box1.x, box2.x].max
      y1 = [box1.y, box2.y].max
      x2 = [box1.endx, box2.endx].min
      y2 = [box1.endy, box2.endy].min

      intersection_width = [0, x2 - x1].max
      intersection_height = [0, y2 - y1].max
      intersection_area = intersection_width * intersection_height

      return 0.0 if intersection_area.zero?

      box1_area = box1.w * box1.h
      box2_area = box2.w * box2.h
      union_area = box1_area + box2_area - intersection_area

      intersection_area / union_area
    end

    def boxes_overlap?(box1, box2)
      !(box1.endx < box2.x || box2.endx < box1.x || box1.endy < box2.y || box2.endy < box1.y)
    end

    def increase_confidence_for_overlapping_fields(image_fields, text_fields, confidence: 1, by: 1.0)
      return image_fields if text_fields.blank?

      image_fields.map do |image_field|
        next if image_field.confidence >= confidence
        next if image_field.type != 'text'

        text_fields.each do |text_field|
          break if text_field.y > image_field.endy

          next if text_field.endy < image_field.y

          next unless boxes_overlap?(image_field, text_field)
          next if calculate_iou(image_field, text_field) < 0.4

          break image_field.confidence += by
        end
      end

      image_fields
    end
    # rubocop:enable Metrics, Style
  end
end
