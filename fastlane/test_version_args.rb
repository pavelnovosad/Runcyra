# frozen_string_literal: true

require 'minitest/autorun'
require_relative 'version_args'

class VersionArgsTest < Minitest::Test
  def test_valid_semver_tag_and_run_number
    args = RuncyraVersionArgs.resolve_flutter_version_args(
      'GITHUB_REF' => 'refs/tags/v2.0.0',
      'GITHUB_REF_NAME' => 'v2.0.0',
      'GITHUB_RUN_NUMBER' => '42'
    )
    assert_equal ['--build-name=2.0.0', '--build-number=42'], args
  end

  def test_valid_prerelease_and_build_metadata_tag
    args = RuncyraVersionArgs.resolve_flutter_version_args(
      'GITHUB_REF' => 'refs/tags/v2.1.0-rc.1+99',
      'GITHUB_REF_NAME' => 'v2.1.0-rc.1+99',
      'BUILD_NUMBER' => '100'
    )
    assert_equal ['--build-name=2.1.0-rc.1', '--build-number=100'], args
  end

  def test_valid_explicit_build_name_and_number
    args = RuncyraVersionArgs.resolve_flutter_version_args(
      'BUILD_NAME' => '2.0.0',
      'BUILD_NUMBER' => '1'
    )
    assert_equal ['--build-name=2.0.0', '--build-number=1'], args
  end

  def test_manual_branch_dispatch_without_build_name
    args = RuncyraVersionArgs.resolve_flutter_version_args(
      'GITHUB_REF' => 'refs/heads/main',
      'GITHUB_REF_NAME' => 'main',
      'GITHUB_RUN_NUMBER' => '7'
    )
    assert_equal ['--build-number=7'], args
  end

  def test_rejects_command_injection_in_build_name
    payloads = [
      '1.0.0$(id)',
      '1.0.0;id',
      '1.0.0`id`',
      "1.0.0\nid",
      '1.0.0 --dart-define=EVIL=1',
      ' 1.0.0',
      '1.0.0 '
    ]
    payloads.each do |payload|
      assert_raises(ArgumentError, "Expected rejection for #{payload.inspect}") do
        RuncyraVersionArgs.resolve_flutter_version_args('BUILD_NAME' => payload)
      end
    end
  end

  def test_rejects_invalid_tag_refs
    %w[vnext v2.0.0;id v2.0.0$(whoami) v2.0].each do |tag|
      assert_raises(ArgumentError, "Expected rejection for tag #{tag.inspect}") do
        RuncyraVersionArgs.resolve_flutter_version_args(
          'GITHUB_REF' => "refs/tags/#{tag}",
          'GITHUB_REF_NAME' => tag
        )
      end
    end
  end

  def test_rejects_invalid_build_number
    ['0', '-1', '1;id', "1\n2", 'abc', ' 5'].each do |num|
      assert_raises(ArgumentError, "Expected rejection for build number #{num.inspect}") do
        RuncyraVersionArgs.resolve_flutter_version_args('BUILD_NUMBER' => num)
      end
    end
  end
end
