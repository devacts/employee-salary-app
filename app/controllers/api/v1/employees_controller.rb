module Api
  module V1
    class EmployeesController < BaseController
      WRITABLE_ATTRIBUTES = %i[
        first_name last_name email job_title country_code salary employment_type hire_date
      ].freeze

      # Email is the only unique attribute. The index catches a duplicate saved
      # between this request's validation and its insert.
      rescue_from ActiveRecord::RecordNotUnique do
        render_validation_failed(Employee, { email: [ "has already been taken" ] })
      end

      rescue_from Employee::TerminatedError do |error|
        render_error(status: :unprocessable_content, code: "employee_terminated", message: error.message)
      end

      rescue_from Employee::AlreadyTerminatedError do |error|
        render_error(status: :unprocessable_content, code: "already_terminated", message: error.message)
      end

      rescue_from EmployeesSearch::InvalidParams do |error|
        render_error(status: :bad_request, code: "invalid_param", message: error.message, details: error.details)
      end

      def index
        result = EmployeesSearch.new(request.query_parameters).call

        render json: {
          data: result.employees.map { |employee| EmployeeSerializer.new(employee).as_json },
          meta: result.to_h.slice(:page, :per_page, :total_count, :total_pages)
        }
      end

      def show
        render_employee(Employee.find(params[:id]))
      end

      def create
        employee = Employee.new(employee_params)
        employee.save!

        render_employee(employee, status: :created, location: api_v1_employee_path(employee))
      end

      def update
        employee = Employee.find(params[:id])
        employee.update_active!(employee_params)

        render_employee(employee)
      end

      # Terminates the employee; the row is not removed.
      def destroy
        employee = Employee.find(params[:id])
        employee.terminate!

        render_employee(employee)
      end

      private

      def employee_params
        params.expect(employee: WRITABLE_ATTRIBUTES)
      end

      def render_employee(employee, **options)
        render json: { data: EmployeeSerializer.new(employee).as_json }, **options
      end
    end
  end
end
