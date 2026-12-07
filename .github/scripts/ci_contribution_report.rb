#!/usr/bin/env ruby
require "json"

# Summarizes CI workflow runs and failed checks into regression-catch contribution rates.
module CiContributionReport
  CONTRACT_GUARD_PATTERN = Regexp.union(
    /no longer matches/i,
    /Failed to parse version/i,
    /Invalid /,
    /Expected exactly one/i,
    /SHA256 mismatch/i,
    /too small/i,
    /has no -g<sha>/i,
    /does not match PackageInfo/i
  )

  ENV_OR_UPSTREAM_PATTERN = Regexp.union(
    /curl:\s*\(\d+\)/i,
    /Connection timed out/i,
    /rate limit/i,
    /returned error:\s*(?:403|404|5\d\d)/i,
    /\bHTTP\s+(?:403|404|5\d\d)\b/i
  )

  module_function

  def normalize_runs(payload)
    raw_runs = payload.is_a?(Hash) ? (payload["workflow_runs"] || []) : Array(payload)
    raw_runs.map { |run| normalize_run(run) }
  end

  def normalize_run(run)
    {
      "name" => run["name"] || run["workflowName"] || "unknown",
      "event" => run["event"].to_s,
      "conclusion" => run["conclusion"].to_s,
      "head_branch" => (run["head_branch"] || run["headBranch"]).to_s,
      "head_sha" => (run["head_sha"] || run["headSha"]).to_s,
      "created_at" => (run["created_at"] || run["createdAt"]).to_s,
      "error_message" => (run["error_message"] || "").to_s
    }
  end

  def pr_fixed_later?(failed_run, all_runs)
    return false unless failed_run["event"] == "pull_request"

    branch = failed_run["head_branch"]
    sha = failed_run["head_sha"]
    return false if branch.empty? || sha.empty?

    failed_at = failed_run["created_at"]
    all_runs.any? do |candidate|
      next false unless candidate["name"] == failed_run["name"]
      next false unless candidate["event"] == "pull_request"
      next false unless candidate["head_branch"] == branch
      next false unless candidate["conclusion"] == "success"
      next false if candidate["head_sha"].empty? || candidate["head_sha"] == sha

      failed_at.empty? || candidate["created_at"].empty? || candidate["created_at"] >= failed_at
    end
  end

  def classify_failure(run, all_runs)
    return :env_or_upstream if run["conclusion"] == "cancelled"

    msg = run["error_message"]
    return :regression_caught if !msg.empty? && msg.match?(CONTRACT_GUARD_PATTERN)
    return :regression_caught if pr_fixed_later?(run, all_runs)
    return :env_or_upstream if !msg.empty? && msg.match?(ENV_OR_UPSTREAM_PATTERN)

    :unknown
  end

  def summarize(payload)
    runs = normalize_runs(payload)
    grouped = runs.group_by { |r| r["name"] }

    rows = grouped.map do |workflow, wf_runs|
      failures = wf_runs.select { |r| r["conclusion"] == "failure" }
      counts = { regression_caught: 0, env_or_upstream: 0, unknown: 0 }

      failures.each do |failed_run|
        category = classify_failure(failed_run, runs)
        counts[category] += 1
      end

      total = wf_runs.size
      rate = total.positive? ? (counts[:regression_caught].to_f / total * 100.0) : 0.0

      {
        workflow: workflow,
        runs: total,
        failures: failures.size,
        regression_caught: counts[:regression_caught],
        env_or_upstream: counts[:env_or_upstream],
        unknown: counts[:unknown],
        contribution_rate: rate.round(2)
      }
    end

    rows.sort_by { |row| [-row[:contribution_rate], -row[:runs], row[:workflow]] }
  end

  def zero_catch_workflows(rows)
    rows.select { |row| row[:regression_caught].zero? }.map { |row| row[:workflow] }
  end

  def format_markdown(rows)
    lines = [
      "| Workflow | Runs | Failures | Regressions Caught | Env/Upstream | Unknown | Contribution Rate |",
      "| --- | ---: | ---: | ---: | ---: | ---: | ---: |"
    ]

    rows.each do |row|
      lines << format(
        "| %s | %d | %d | %d | %d | %d | %.2f%% |",
        row[:workflow],
        row[:runs],
        row[:failures],
        row[:regression_caught],
        row[:env_or_upstream],
        row[:unknown],
        row[:contribution_rate]
      )
    end

    zero_catch = zero_catch_workflows(rows)
    lines << ""
    if zero_catch.empty?
      lines << "Zero-catch workflows: none"
    else
      lines << "Zero-catch workflows: #{zero_catch.join(', ')}"
    end

    lines.join("\n")
  end
end

if __FILE__ == $PROGRAM_NAME
  input = if ARGV[0]
    File.read(ARGV[0])
  else
    $stdin.read
  end

  payload = JSON.parse(input)
  rows = CiContributionReport.summarize(payload)
  puts CiContributionReport.format_markdown(rows)
end
