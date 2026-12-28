# frozen_string_literal: true

module Templates
  module CreateAttachments
    PDF_CONTENT_TYPE = 'application/pdf'
    ZIP_CONTENT_TYPE = 'application/zip'
    X_ZIP_CONTENT_TYPE = 'application/x-zip-compressed'
    JSON_CONTENT_TYPE = 'application/json'
    WORD_EXTENSIONS = %w[.docx .doc .odt .rtf].freeze
    DOCUMENT_EXTENSIONS = %w[.docx .doc .xlsx .xls .odt .rtf].freeze

    DOCUMENT_CONTENT_TYPES = %w[
      application/vnd.openxmlformats-officedocument.wordprocessingml.document
      application/msword
      application/vnd.openxmlformats-officedocument.spreadsheetml.sheet
      application/vnd.ms-excel
      application/vnd.oasis.opendocument.text
      application/rtf
    ].freeze

    ANNOTATIONS_SIZE_LIMIT = 6.megabytes
    MAX_ZIP_SIZE = 100.megabytes
    InvalidFileType = Class.new(StandardError)
    PdfEncrypted = Class.new(StandardError)

    module_function

    def call(template, params, extract_fields: false, dynamic: false)
      documents = []
      dynamic_documents = []

      extract_zip_files(params[:files].presence || params[:file]).each do |file|
        docs, dynamic_docs = handle_file_types(template, file, params, extract_fields:, dynamic:)

        documents.push(*docs)
        dynamic_documents.push(*dynamic_docs)
      end

      [documents, dynamic_documents]
    end

    def handle_pdf_or_image(template, file, document_data = nil, params = {}, extract_fields: false, metadata: {})
      document_data ||= file.read

      unless file.content_type == PDF_CONTENT_TYPE
        document = create_document(template, file, document_data, metadata)

        return Templates::ProcessDocument.call(document, document_data, extract_fields:)
      end

      doc = Pdfium::Document.open_bytes(document_data, params[:password])

      document_data = decrypt_document(doc) if doc.encrypted?

      annotations =
        document_data.size < ANNOTATIONS_SIZE_LIMIT ? Templates::BuildPdfiumAnnotations.call(doc) : []

      document = create_document(template, file, document_data, metadata, annotations)

      Templates::ProcessDocument.call(document, document_data, extract_fields:, doc:)
    rescue Pdfium::PasswordError
      raise PdfEncrypted
    ensure
      doc&.close
    end

    def decrypt_document(doc)
      io = StringIO.new

      doc.save(io, flags: Pdfium::FPDF_REMOVE_SECURITY)

      io.tap(&:rewind).read
    end

    def create_document(template, file, document_data, metadata, annotations = nil)
      sha256 = Base64.urlsafe_encode64(Digest::SHA256.digest(document_data))

      blob = ActiveStorage::Blob.create_and_upload!(
        io: StringIO.new(document_data),
        filename: file.original_filename.tr('/', '-'),
        metadata: {
          **metadata,
          identified: file.content_type == PDF_CONTENT_TYPE,
          analyzed: file.content_type == PDF_CONTENT_TYPE,
          pdf: { annotations: }.compact_blank, sha256:
        }.compact_blank,
        content_type: file.content_type
      )

      template.save! if template.new_record?

      template.documents.create!(blob:)
    end

    def extract_zip_files(files)
      extracted_files = []

      Array.wrap(files).each do |file|
        if file.content_type == ZIP_CONTENT_TYPE || file.content_type == X_ZIP_CONTENT_TYPE
          total_size = 0

          Zip::File.open(file.tempfile).each do |entry|
            next if entry.directory?

            tempfile = Tempfile.new(entry.name)
            tempfile.binmode

            total_size += entry.get_input_stream do |in_stream|
              IO.copy_stream(in_stream, tempfile, MAX_ZIP_SIZE - total_size + 1)
            end

            raise InvalidFileType, 'zip_too_large' if total_size > MAX_ZIP_SIZE

            tempfile.rewind

            type = Marcel::MimeType.for(tempfile, name: entry.name)

            next if type.exclude?('image') &&
                    type != PDF_CONTENT_TYPE &&
                    type != JSON_CONTENT_TYPE &&
                    DOCUMENT_CONTENT_TYPES.exclude?(type)

            extracted_files << ActionDispatch::Http::UploadedFile.new(
              filename: File.basename(entry.name),
              type:,
              tempfile:
            )
          end
        else
          extracted_files << file
        end
      end

      extracted_files
    end

    def handle_file_types(template, file, params, extract_fields:, dynamic: false)
      if file.content_type.include?('image') || file.content_type == PDF_CONTENT_TYPE
        return [handle_pdf_or_image(template, file, file.read, params, extract_fields:), []]
      end

      if File.extname(file.original_filename.to_s).downcase.in?(WORD_EXTENSIONS)
        return [handle_word_document(template, file, params), []]
      end

      raise InvalidFileType, "#{file.content_type}/#{dynamic}"
    end

    def handle_word_document(template, file, params)
      pdf = WordCraft.open_buffer(file, &:to_pdf)

      pdf_file = ActionDispatch::Http::UploadedFile.new(
        tempfile: StringIO.new(pdf),
        filename: "#{File.basename(file.original_filename, '.*')}.pdf",
        type: PDF_CONTENT_TYPE
      )

      handle_pdf_or_image(template, pdf_file, pdf, params)
    end

    def document_extensions
      Docuseal.advanced_formats? ? DOCUMENT_EXTENSIONS : WORD_EXTENSIONS
    end
  end
end
