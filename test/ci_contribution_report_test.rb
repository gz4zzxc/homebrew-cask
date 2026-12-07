require_relative "test_helper"
require File.join(TestHelper::REPO_ROOT, ".github/scripts/ci_contribution_report")

class CiContributionReportTest < Minitest::Test
  def test_classifies_regressions_env_failures_and_unknowns
    runs = [
      # PR check fails then fixed on same branch with a different SHA -> regression_caught
      {
        "name" => "Lint Casks",
        "event" => "pull_request",
        "conclusion" => "failure",
        "head_branch" => "fix/my-cask",
        "head_sha" => "1111111",
        "created_at" => "2026-12-01T10:00:00Z"
      },
      {
        "name" => "Lint Casks",
        "event" => "pull_request",
        "conclusion" => "success",
        "head_branch" => "fix/my-cask",
        "head_sha" => "2222222",
        "created_at" => "2026-12-01T10:05:00Z"
      },
      # Contract guard error on scheduled workflow -> regression_caught
      {
        "name" => "Update Longbridge Desktop Cask",
        "event" => "schedule",
        "conclusion" => "failure",
        "error_message" => "::error::Manifest asset URL no longer matches the Cask URL template"
      },
      {
        "name" => "Update Longbridge Desktop Cask",
        "event" => "schedule",
        "conclusion" => "success"
      },
      # Curl 403 rate limit -> env_or_upstream
      {
        "name" => "Update Adobe Downloader Cask",
        "event" => "schedule",
        "conclusion" => "failure",
        "error_message" => "curl: (56) The requested URL returned error: 403"
      },
      {
        "name" => "Update Adobe Downloader Cask",
        "event" => "schedule",
        "conclusion" => "success"
      },
      # Expired/missing error details -> unknown
      {
        "name" => "Update Eudic Cask",
        "event" => "schedule",
        "conclusion" => "failure"
      }
    ]

    summary = CiContributionReport.summarize({ "workflow_runs" => runs })
    by_wf = {}
    summary.each { |row| by_wf[row[:workflow]] = row }

    assert_equal 1, by_wf["Lint Casks"][:regression_caught]
    assert_equal 50.0, by_wf["Lint Casks"][:contribution_rate]

    assert_equal 1, by_wf["Update Longbridge Desktop Cask"][:regression_caught]
    assert_equal 50.0, by_wf["Update Longbridge Desktop Cask"][:contribution_rate]

    assert_equal 0, by_wf["Update Adobe Downloader Cask"][:regression_caught]
    assert_equal 1, by_wf["Update Adobe Downloader Cask"][:env_or_upstream]
    assert_equal 0.0, by_wf["Update Adobe Downloader Cask"][:contribution_rate]

    assert_equal 1, by_wf["Update Eudic Cask"][:unknown]

    zero_catch = CiContributionReport.zero_catch_workflows(summary)
    assert_equal ["Update Adobe Downloader Cask", "Update Eudic Cask"].sort, zero_catch.sort

    markdown = CiContributionReport.format_markdown(summary)
    assert_includes markdown, "| Workflow | Runs | Failures | Regressions Caught |"
    assert_includes markdown, "| Lint Casks | 2 | 1 | 1 | 0 | 0 | 50.00% |"
    assert_includes markdown, "Zero-catch workflows:"
  end
end
