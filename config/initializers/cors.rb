# Lets a browser (web) frontend on another origin call this API. Native mobile apps do not need it.
#   CORS_ORIGINS="https://app.example.com,https://admin.example.com"   (comma separated)
# Development and test allow every origin when CORS_ORIGINS is not set; production allows NONE until it is set.
allowed_origins = ENV["CORS_ORIGINS"].to_s.split(",").map(&:strip).reject(&:empty?)
allowed_origins = [ "*" ] if allowed_origins.empty? && !Rails.env.production?

if allowed_origins.any?
  Rails.application.config.middleware.insert_before 0, Rack::Cors do
    allow do
      origins(*allowed_origins)
      resource "/api/*",
               headers: :any,
               methods: [ :get, :post, :put, :patch, :delete, :options, :head ],
               max_age: 600
    end
  end
end
