module Api
  module V1
    class EmployeesController < BaseController
      def show
        employee = Employee.find(params[:id])

        render json: { data: EmployeeSerializer.new(employee).as_json }
      end
    end
  end
end
