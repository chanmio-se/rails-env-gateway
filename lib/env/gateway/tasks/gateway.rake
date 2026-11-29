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
        puts "#{row[:name]}\towner=#{row[:owner]}\tprovider=#{row[:provider]}" \
             "\tmetadata_keys=#{row[:metadata_keys].join(',')}"
      end
    end

    desc "Fetch a credential by NAME (prints metadata only)"
    task :fetch, [:name] => :environment do |_task, args|
      raise ArgumentError, "NAME is required" if args[:name].to_s.empty?

      credential = Env::Gateway.fetch(args[:name])
      summary = credential.safe_summary
      puts "name=#{summary[:name]} version=#{summary[:version]} source=#{summary[:source]}" \
           " fetched_at=#{summary[:fetched_at]}"
    end
  end
end
