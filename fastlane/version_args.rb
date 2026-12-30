# frozen_string_literal: true

# Strict SemVer validation and argv-safe Flutter version flag builder.
# Used by fastlane/Fastfile and tested standalone via fastlane/test_version_args.rb.
module RuncyraVersionArgs
  # Accepts strict SemVer core + optional prerelease (no build metadata).
  BUILD_NAME_REGEX = /\A\d+\.\d+\.\d+(?:-[0-9A-Za-z-]+(?:\.[0-9A-Za-z-]+)*)?\z/
  # Accepts strict SemVer tag with optional prerelease and build metadata.
  SEMVER_TAG_REGEX = /\Av(\d+\.\d+\.\d+(?:-[0-9A-Za-z-]+(?:\.[0-9A-Za-z-]+)*)?)(?:\+[0-9A-Za-z-]+(?:\.[0-9A-Za-z-]+)*)?\z/
  # Positive integer build number only.
  BUILD_NUMBER_REGEX = /\A[1-9]\d*\z/

  module_function

  def resolve_flutter_version_args(env = ENV)
    args = []

    raw_build_name = env['BUILD_NAME'].to_s
    if raw_build_name.empty?
      ref_name = env['GITHUB_REF_NAME'].to_s
      if !ref_name.empty? && env['GITHUB_REF'].to_s.start_with?('refs/tags/')
        match = SEMVER_TAG_REGEX.match(ref_name)
        raise ArgumentError, "Invalid release tag '#{ref_name}': expected strict SemVer (e.g. v2.0.0)" unless match

        build_name = match[1]
      elsif !ref_name.empty? && ref_name.start_with?('v')
        match = SEMVER_TAG_REGEX.match(ref_name)
        raise ArgumentError, "Invalid release tag '#{ref_name}': expected strict SemVer (e.g. v2.0.0)" unless match

        build_name = match[1]
      else
        build_name = ''
      end
    else
      build_name = raw_build_name
      unless BUILD_NAME_REGEX.match?(build_name)
        raise ArgumentError, "Invalid BUILD_NAME '#{build_name}': expected strict SemVer core/prerelease"
      end
    end

    raw_build_number = env['BUILD_NUMBER'].to_s
    if raw_build_number.empty?
      gh_num = env['GITHUB_RUN_NUMBER'].to_s
      if !gh_num.empty?
        unless BUILD_NUMBER_REGEX.match?(gh_num)
          raise ArgumentError, "Invalid GITHUB_RUN_NUMBER '#{gh_num}': expected positive integer"
        end

        build_number = gh_num
      else
        build_number = ''
      end
    else
      build_number = raw_build_number
      unless BUILD_NUMBER_REGEX.match?(build_number)
        raise ArgumentError, "Invalid BUILD_NUMBER '#{build_number}': expected positive integer"
      end
    end

    args << "--build-name=#{build_name}" unless build_name.empty?
    args << "--build-number=#{build_number}" unless build_number.empty?
    args
  end
end
