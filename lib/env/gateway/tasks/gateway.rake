# frozen_string_literal: true

namespace :env do
  namespace :gateway do
    desc "Show registered credentials and lifecycle status (never prints values)"
    task status: :environment do
      rows = Env::Gateway.status
      if rows.empty?
        puts "No credentials registered."
        next
      end

      rows.each do |row|
        fields = row[:fields] ? "\tfields=#{row[:fields].join(',')}" : ""
        puts "#{row[:name]}\towner=#{row[:owner]}" \
             "\tmetadata_keys=#{row[:metadata_keys].join(',')}#{fields}"
      end
    end

    desc "Fetch a credential by NAME (prints metadata only)"
    task :fetch, [:name] => :environment do |_task, args|
      raise ArgumentError, "NAME is required" if args[:name].to_s.empty?

      credential = Env::Gateway.fetch(args[:name])
      summary = credential.safe_summary
      puts "name=#{summary[:name]} fingerprint=#{summary[:fingerprint]} source=#{summary[:source]}" \
           " fetched_at=#{summary[:fetched_at]}"
    end

    desc "Fetch a service credential set by NAME (never prints secret values)"
    task :service, [:name] => :environment do |_task, args|
      raise ArgumentError, "NAME is required" if args[:name].to_s.empty?

      summary = Env::Gateway.service(args[:name]).safe_summary
      puts "name=#{summary[:name]} owner=#{summary[:owner]} fields=#{summary[:fields].keys.join(',')}"
      summary[:fields].each do |field, field_summary|
        detail = if field_summary.key?(:value)
                   "value=#{field_summary[:value]}"
                 else
                   "fingerprint=#{field_summary[:fingerprint]}"
                 end
        puts "  #{field}\tsource=#{field_summary[:source]}\t#{detail}"
      end
    end
  end
end
