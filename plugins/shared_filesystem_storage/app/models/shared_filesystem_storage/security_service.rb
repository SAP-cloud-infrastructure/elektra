# frozen_string_literal: true

module SharedFilesystemStorage
  # This class implements the sevice security
  class SecurityService < Core::ServiceLayer::Model
    # Set by the caller; the API doesn't expose whether the service is
    # attached to a share network (only share networks know their services).
    attr_accessor :in_use

    def attributes_for_update
      attrs =
        if in_use
          # The API only accepts these for security services in use.
          {
            "name" => read("name"),
            "description" => read("description"),
            "password" => read("password"),
          }
        else
          {
            "type" => read("type"),
            "name" => read("name"),
            "dns_ip" => read("dns_ip"),
            "description" => read("description"),
            "user" => read("user"),
            "password" => read("password"),
            "domain" => read("domain"),
            "server" => read("server"),
            "ou" => read("ou"),
          }
        end
      attrs.delete_if { |_, v| v.blank? }
    end
  end
end
