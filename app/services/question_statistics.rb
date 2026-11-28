class QuestionStatistics
  PER_PAGE = 25
  SORTS = {
    "recent" => "answer_stats.last_answered_at DESC, questions.id ASC",
    "mistakes" => "answer_stats.incorrect_count DESC, answer_stats.attempts_count DESC, questions.id ASC"
  }.freeze

  # UNION ALL counts each submitted practice answer and each answered exam slot once.
  # Unanswered exam slots and merely viewing feedback never add to the statistics.
  EVENTS_SQL = <<~SQL.freeze
    SELECT answer_options.question_id, answer_attempts.user_id, answer_attempts.correct, answer_attempts.created_at AS answered_at
    FROM answer_attempts
    INNER JOIN answer_options ON answer_options.id = answer_attempts.answer_option_id
    UNION ALL
    SELECT exam_questions.question_id, exams.user_id, exam_questions.correct, exam_questions.answered_at
    FROM exam_questions
    INNER JOIN exams ON exams.id = exam_questions.exam_id
    WHERE exam_questions.answer_option_id IS NOT NULL
  SQL

  COUNTS_SQL = <<~SQL.freeze
    SELECT question_id, user_id, COUNT(*) AS attempts_count,
      COUNT(*) FILTER (WHERE correct = TRUE) AS correct_count,
      COUNT(*) FILTER (WHERE correct = FALSE) AS incorrect_count,
      MAX(answered_at) AS last_answered_at
    FROM (#{EVENTS_SQL}) answer_events
    GROUP BY question_id, user_id
  SQL

  def initialize(user:, category: nil, query: nil, mistakes_only: false, sort: "recent", page: 1)
    raise ArgumentError, "Потрібен збережений профіль" unless user&.id
    @user_id = user.id
    @category = category.presence
    @query = query.to_s.strip.first(200)
    @mistakes_only = mistakes_only
    @sort = SORTS.key?(sort) ? sort : "recent"
    @page = [page.to_i, 1].max
  end

  def scope
    @scope ||= begin
      relation = Question.joins("INNER JOIN (#{COUNTS_SQL}) answer_stats ON answer_stats.question_id = questions.id").where("answer_stats.user_id = ?", @user_id)
      relation = relation.for_category(@category) if @category
      relation = relation.where("questions.body ILIKE ?", "%#{Question.sanitize_sql_like(@query)}%") if @query.present?
      relation = relation.where("answer_stats.incorrect_count > 0") if @mistakes_only
      relation
    end
  end

  def questions
    with_counts(scope).includes(:section).order(Arel.sql(SORTS.fetch(@sort))).offset((@page - 1) * PER_PAGE).limit(PER_PAGE)
  end

  def summary
    values = scope.pick(Arel.sql("COUNT(*)"), Arel.sql("COALESCE(SUM(answer_stats.attempts_count), 0)"), Arel.sql("COALESCE(SUM(answer_stats.incorrect_count), 0)"))
    { questions: values[0].to_i, attempts: values[1].to_i, mistakes: values[2].to_i }
  end

  def find_question(id)
    with_counts(scope).includes(:section, :answer_options, :question_images).find(id)
  end

  private

  def with_counts(relation)
    relation.select("questions.*, answer_stats.attempts_count, answer_stats.correct_count, answer_stats.incorrect_count, answer_stats.last_answered_at")
  end
end
